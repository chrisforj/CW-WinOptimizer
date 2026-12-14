using System;
using System.Collections.Generic;
using System.Collections.ObjectModel;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Management.Automation;
using System.Management.Automation.Host;
using System.Management.Automation.Runspaces;
using System.Runtime.InteropServices;
using System.Security;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Windows.Forms;
using System.Reflection;

[assembly: AssemblyTitle("CW-WinOptimizer")]
[assembly: AssemblyDescription("CW Native Engine 3.0 preview")]
[assembly: AssemblyCompany("CW TECH")]
[assembly: AssemblyProduct("CW-WinOptimizer")]
[assembly: AssemblyVersion("9.13.10.0")]
[assembly: AssemblyFileVersion("9.13.10.0")]

internal sealed class CWHost : PSHost {
    private readonly Guid id = Guid.NewGuid();
    private readonly CWHostUI ui = new CWHostUI();
    internal int ExitCode;
    public override string Name { get { return "CW Native Engine"; } }
    public override Version Version { get { return new Version(3,0); } }
    public override Guid InstanceId { get { return id; } }
    public override CultureInfo CurrentCulture { get { return CultureInfo.CurrentCulture; } }
    public override CultureInfo CurrentUICulture { get { return CultureInfo.CurrentUICulture; } }
    public override PSHostUserInterface UI { get { return ui; } }
    public override void SetShouldExit(int exitCode) { ExitCode=exitCode; }
    public override void EnterNestedPrompt() { throw new NotSupportedException("Nested console prompts are unavailable."); }
    public override void ExitNestedPrompt() { throw new NotSupportedException(); }
    public override void NotifyBeginApplication() {}
    public override void NotifyEndApplication() {}
}
internal sealed class CWHostUI : PSHostUserInterface {
    // The existing WPF app owns all interactive prompts. Do not silently accept console prompts.
    public override PSHostRawUserInterface RawUI { get { return null; } }
    public override string ReadLine() { throw new NotSupportedException("Console input is unavailable."); }
    public override SecureString ReadLineAsSecureString() { throw new NotSupportedException("Console input is unavailable."); }
    public override Dictionary<string,PSObject> Prompt(string caption,string message,Collection<FieldDescription> descriptions) { throw new NotSupportedException("Use the graphical interface."); }
    public override PSCredential PromptForCredential(string caption,string message,string userName,string targetName) { throw new NotSupportedException("Use the graphical interface."); }
    public override PSCredential PromptForCredential(string caption,string message,string userName,string targetName,PSCredentialTypes allowedCredentialTypes,PSCredentialUIOptions options) { throw new NotSupportedException("Use the graphical interface."); }
    public override int PromptForChoice(string caption,string message,Collection<ChoiceDescription> choices,int defaultChoice) { throw new NotSupportedException("Use the graphical interface."); }
    public override void Write(string value) {}
    public override void Write(ConsoleColor foregroundColor,ConsoleColor backgroundColor,string value) {}
    public override void WriteLine(string value) {}
    public override void WriteErrorLine(string value) {}
    public override void WriteDebugLine(string message) {}
    public override void WriteProgress(long sourceId,ProgressRecord record) {}
    public override void WriteVerboseLine(string message) {}
    public override void WriteWarningLine(string message) {}
}
internal static class Program {
    [DllImport("shell32.dll",CharSet=CharSet.Unicode,ExactSpelling=true)]
    private static extern int SetCurrentProcessExplicitAppUserModelID(string appId);
    private static string InstalledRoot {
        get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles),"CW-WinOptimizer-Native-Beta"); }
    }
    private static string BlobHash(byte[] bytes) {
        int skip=bytes.Length>=3 && bytes[0]==239 && bytes[1]==187 && bytes[2]==191 ? 3 : 0;
        byte[] prefix=Encoding.ASCII.GetBytes("blob "+(bytes.Length-skip).ToString(CultureInfo.InvariantCulture)+"\0");
        using(var sha=SHA1.Create()) {
            sha.TransformBlock(prefix,0,prefix.Length,prefix,0);
            sha.TransformFinalBlock(bytes,skip,bytes.Length-skip);
            return BitConverter.ToString(sha.Hash).Replace("-","").ToLowerInvariant();
        }
    }
    private static void RejectReparse(string path) {
        if ((File.GetAttributes(path)&FileAttributes.ReparsePoint)!=0) throw new InvalidDataException("Unexpected link in engine path.");
    }
    private static string ResolveEngine(string[] args) {
        string root=Path.GetFullPath(AppDomain.CurrentDomain.BaseDirectory).TrimEnd(Path.DirectorySeparatorChar);
        if(!String.Equals(root,InstalledRoot,StringComparison.OrdinalIgnoreCase)) throw new InvalidOperationException("Install CW-WinOptimizer in its protected Program Files directory first.");
        string engineDir=Path.Combine(root,"engine");
        RejectReparse(root); RejectReparse(engineDir);
        string path=Path.Combine(engineDir,"CW-WinOptimizer-2.4.ps1");
        if(args.Length!=0) throw new InvalidOperationException("Beta updates require a new verified Beta Setup until a separate update channel is available.");
        if(args.Length==0) {
            foreach(string key in new[]{"CW_RUNNING_COMMIT","CW_PENDING_UPDATE_COMMIT","CW_UPDATE_READY_FILE","CW_UPDATE_READY_EVENT"}) Environment.SetEnvironmentVariable(key,null);
        } else {
            if(args.Length!=3 || args[0]!="--update" || !Regex.IsMatch(args[1],@"\Acw-update-[a-f0-9]{32}\.ps1\z") || !Regex.IsMatch(args[2],@"\A[a-f0-9]{40}\z"))
                throw new ArgumentException("Invalid update arguments.");
            path=Path.Combine(engineDir,args[1]);
            RejectReparse(path);
            if(!String.Equals(BlobHash(File.ReadAllBytes(path)),args[2],StringComparison.Ordinal)) throw new InvalidDataException("Native update integrity mismatch.");
        }
        RejectReparse(path);
        return path;
    }
    private static int RunEngine(string path,bool test) {
        var host=new CWHost();
        // Use Windows PowerShell 5.1's installed runtime, not a separate process.
        // RemoteSigned permits the locally installed payload; Group Policy still takes precedence.
        var state=InitialSessionState.CreateDefault();
        state.ExecutionPolicy=Microsoft.PowerShell.ExecutionPolicy.RemoteSigned;
        using(var space=RunspaceFactory.CreateRunspace(host,state)) {
            space.ApartmentState=ApartmentState.STA;
            space.ThreadOptions=PSThreadOptions.UseCurrentThread;
            space.Open();
            var previous=Runspace.DefaultRunspace;
            Runspace.DefaultRunspace=space;
            try {
                using(var ps=PowerShell.Create()) {
                    ps.Runspace=space;
                    if(test) {
                        ps.AddScript(@"
$ErrorActionPreference = 'Stop'
if ($Host.Name -ne 'CW Native Engine') { throw 'Host name mismatch' }
if ([Threading.Thread]::CurrentThread.GetApartmentState() -ne 'STA') { throw 'STA required' }
if ((Get-Process -Id $PID).ProcessName -ne 'CW-WinOptimizer') { throw 'Unexpected process name' }
Write-Host 'Host output smoke test'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
$window = [Windows.Window]::new()
$window.Title = 'Native host smoke test'
$script:cwSmokeTick = $false
$script:cwSmokeFrame = [Windows.Threading.DispatcherFrame]::new()
$timer = [Windows.Threading.DispatcherTimer]::new()
$timer.Interval = [TimeSpan]::FromMilliseconds(25)
$timer.Add_Tick({ $script:cwSmokeTick = $true; $script:cwSmokeFrame.Continue = $false })
$timer.Start()
try { [Windows.Threading.Dispatcher]::PushFrame($script:cwSmokeFrame) } finally { $timer.Stop() }
if (-not $script:cwSmokeTick) { throw 'Dispatcher callback failed' }
$window.Close()
$worker = [PowerShell]::Create()
try {
    [void]$worker.AddScript('42')
    $async = $worker.BeginInvoke()
    $result = @($worker.EndInvoke($async))
    if ($result.Count -ne 1 -or [int]$result[0] -ne 42) { throw 'Background worker failed' }
} finally { $worker.Dispose() }
'CW_NATIVE_OK'
");
                    } else ps.AddCommand(path);
                    var result=ps.Invoke();
                    if(ps.InvocationStateInfo.State==PSInvocationState.Failed) throw new InvalidOperationException("CW engine failed.",ps.InvocationStateInfo.Reason);
                    if(test && (ps.HadErrors || result.Count!=1 || result[0].ToString()!="CW_NATIVE_OK")) throw new InvalidOperationException("Native host self-test failed.");
                    return host.ExitCode;
                }
            } finally { Runspace.DefaultRunspace=previous; }
        }
    }
    [STAThread]
    private static int Main(string[] args) {
        bool test=args.Length==1 && args[0]=="--self-test";
        try {
            SetCurrentProcessExplicitAppUserModelID("CWTech.CWWinOptimizer.NativeBeta");
            return RunEngine(test?null:ResolveEngine(args),test);
        } catch(Exception ex) {
            // No modal UI during CI self-test.
            if(!test) MessageBox.Show(ex.Message,"CW-WinOptimizer",MessageBoxButtons.OK,MessageBoxIcon.Error);
            return 1;
        }
    }
}
