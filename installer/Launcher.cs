using System;
using System.Collections.Generic;
using System.Collections.ObjectModel;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Net;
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
[assembly: AssemblyVersion("9.13.17.0")]
[assembly: AssemblyFileVersion("9.13.17.0")]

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
    // Trust only the dedicated HTTPS Beta manifest; never use a caller-supplied URL.
    private const string BetaManifestUrl = "https://raw.githubusercontent.com/chrisforj/CW-WinOptimizer/native-engine-3-preview/beta-update-manifest.json";
    private static string ManifestField(string json, string name, string pattern, bool quoted) {
        string token = quoted ? "\"" + "(" + pattern + ")" + "\"" : "(" + pattern + ")";
        var matches = Regex.Matches(json, "\"" + Regex.Escape(name) + "\"\\s*:\\s*" + token + "(?=\\s*[,}])", RegexOptions.CultureInvariant);
        if (matches.Count != 1) throw new InvalidDataException("Invalid Beta manifest field: " + name);
        return matches[0].Groups[1].Value;
    }
    private static void VerifyBetaUpdate(string path, string expectedBlob, string commit) {
        for (int attempt=0; ; attempt++) {
            try { VerifyBetaUpdateOnce(path,expectedBlob,commit); return; }
            catch (WebException ex) {
                if (attempt >= 2 || (ex.Status != WebExceptionStatus.Timeout && ex.Status != WebExceptionStatus.ConnectFailure && ex.Status != WebExceptionStatus.ConnectionClosed && ex.Status != WebExceptionStatus.ReceiveFailure)) throw;
                Thread.Sleep(500 * (attempt+1));
            }
        }
    }
    private static void VerifyBetaUpdateOnce(string path, string expectedBlob, string commit) {
        var request = (HttpWebRequest)WebRequest.Create(BetaManifestUrl + "?t=" + DateTime.UtcNow.Ticks.ToString(CultureInfo.InvariantCulture));
        request.AllowAutoRedirect = false;
        request.Timeout = 15000;
        request.ReadWriteTimeout = 15000;
        request.UserAgent = "CW-WinOptimizer-Native-Beta";
        request.CachePolicy = new System.Net.Cache.RequestCachePolicy(System.Net.Cache.RequestCacheLevel.NoCacheNoStore);
        string json;
        using (var response = (HttpWebResponse)request.GetResponse())
        using (var stream = response.GetResponseStream())
        using (var ms = new MemoryStream()) {
            if (response.StatusCode != HttpStatusCode.OK) throw new InvalidDataException("Beta manifest unavailable.");
            var buffer = new byte[1024]; int n;
            while ((n = stream.Read(buffer, 0, buffer.Length)) > 0) {
                if (ms.Length + n > 8192) throw new InvalidDataException("Beta manifest too large.");
                ms.Write(buffer, 0, n);
            }
            json = new UTF8Encoding(false,true).GetString(ms.ToArray());
        }
        if (ManifestField(json,"channel","native-beta",true) != "native-beta" ||
            ManifestField(json,"commit","[a-f0-9]{40}",true) != commit ||
            ManifestField(json,"blob","[a-f0-9]{40}",true) != expectedBlob)
            throw new InvalidDataException("Beta update does not match the published manifest.");
        var minHost = new Version(ManifestField(json,"minHost",@"[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+",true));
        if (Assembly.GetExecutingAssembly().GetName().Version.CompareTo(minHost) < 0)
            throw new InvalidDataException("This Beta update requires a newer verified Setup.");
        long size = long.Parse(ManifestField(json,"size","[0-9]{1,8}",false),CultureInfo.InvariantCulture);
        if(size <= 0 || size > 16777216 || new FileInfo(path).Length > size + 3) throw new InvalidDataException("Invalid Beta payload size.");
        byte[] bytes = File.ReadAllBytes(path);
        int skip = bytes.Length >= 3 && bytes[0] == 239 && bytes[1] == 187 && bytes[2] == 191 ? 3 : 0;
        if (bytes.Length - skip != size || BlobHash(bytes) != expectedBlob) throw new InvalidDataException("Native Beta update integrity mismatch.");
        string source = new UTF8Encoding(false,true).GetString(bytes,skip,bytes.Length-skip);
        if (!Regex.IsMatch(source,@"(?m)^\s*\$script:CWNativeBeta\s*=\s*\$true\s*$"))
            throw new InvalidDataException("Non-Beta payload rejected.");
        string version = ManifestField(json,"version",@"[0-9]+\.[0-9]+\.[0-9]+",true);
        var versionMatch = Regex.Match(source,@"(?m)^\s*\$script:Version\s*=\s*'([0-9.]+)'\s*$");
        if (!versionMatch.Success || versionMatch.Groups[1].Value != version)
            throw new InvalidDataException("Beta payload version mismatch.");
    }
    private static string ResolveEngine(string[] args) {
        string root=Path.GetFullPath(AppDomain.CurrentDomain.BaseDirectory).TrimEnd(Path.DirectorySeparatorChar);
        if(!String.Equals(root,InstalledRoot,StringComparison.OrdinalIgnoreCase)) throw new InvalidOperationException("Install CW-WinOptimizer in its protected Program Files directory first.");
        string engineDir=Path.Combine(root,"engine");
        RejectReparse(root); RejectReparse(engineDir);
        string path=Path.Combine(engineDir,"CW-WinOptimizer-2.4.ps1");
        if(args.Length==0) {
            string fullReady=Environment.GetEnvironmentVariable("CW_BETA_FULL_READY_EVENT") ?? "";
            try {
                using(var gate=Mutex.OpenExisting(@"Global\CWNativeBetaFullUpdate")) {
                    if(!Regex.IsMatch(fullReady,@"\ALocal\\CWNativeFullReady-[a-f0-9]{32}\z")) throw new InvalidOperationException("Native Beta update in progress.");
                    using(var ready=EventWaitHandle.OpenExisting(fullReady)) {}
                }
            } catch(WaitHandleCannotBeOpenedException) {
                if(fullReady.Length!=0) throw new InvalidOperationException("Invalid Beta update context.");
            }
            foreach(string key in new[]{"CW_RUNNING_COMMIT","CW_PENDING_UPDATE_COMMIT","CW_UPDATE_READY_FILE","CW_UPDATE_READY_EVENT"}) Environment.SetEnvironmentVariable(key,null);
        } else {
            if(args.Length!=4 || args[0]!="--update" || !Regex.IsMatch(args[1],@"\Acw-update-[a-f0-9]{32}\.ps1\z") || !Regex.IsMatch(args[2],@"\A[a-f0-9]{40}\z") || !Regex.IsMatch(args[3],@"\A[a-f0-9]{40}\z"))
                throw new ArgumentException("Invalid Beta update arguments.");
            string readyFile = Environment.GetEnvironmentVariable("CW_UPDATE_READY_FILE") ?? "";
            string readyEvent = Environment.GetEnvironmentVariable("CW_UPDATE_READY_EVENT") ?? "";
            if (String.IsNullOrEmpty(readyFile) || !String.Equals(Path.GetDirectoryName(Path.GetFullPath(readyFile)), engineDir, StringComparison.OrdinalIgnoreCase) ||
                !Regex.IsMatch(Path.GetFileName(readyFile),@"\ACWUpdateReady-[a-f0-9]{32}\.ready\z") ||
                !Regex.IsMatch(readyEvent,@"\ALocal\\CWUpdateReady-[a-f0-9]{32}\z") ||
                Environment.GetEnvironmentVariable("CW_PENDING_UPDATE_COMMIT") != args[3] ||
                Environment.GetEnvironmentVariable("CW_RUNNING_COMMIT") != args[3])
                throw new InvalidDataException("Invalid Beta restart context.");
            if (File.Exists(readyFile) || File.Exists(readyFile + ".stage")) throw new InvalidDataException("Stale Beta restart context.");
            using (var ready = EventWaitHandle.OpenExisting(readyEvent)) {
                path=Path.Combine(engineDir,args[1]);
                RejectReparse(path);
                VerifyBetaUpdate(path,args[2],args[3]);
            }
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
            ServicePointManager.SecurityProtocol = SecurityProtocolType.Tls12;
            SetCurrentProcessExplicitAppUserModelID("CWTech.CWWinOptimizer.NativeBeta");
            return RunEngine(test?null:ResolveEngine(args),test);
        } catch(Exception ex) {
            // No modal UI during CI self-test.
            if(!test) {
                try {
                    string dir=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"CW-WinOptimizer-Native-Beta","Updates");
                    Directory.CreateDirectory(dir);
                    var web=ex as WebException;
                    File.AppendAllText(Path.Combine(dir,"restart-status.log"),DateTime.UtcNow.ToString("o")+" | native-host | "+ex.GetType().Name+" | "+(web==null?"startup":web.Status.ToString())+Environment.NewLine);
                } catch {}
            }
            if(!test) MessageBox.Show(ex.Message,"CW-WinOptimizer",MessageBoxButtons.OK,MessageBoxIcon.Error);
            return 1;
        }
    }
}
