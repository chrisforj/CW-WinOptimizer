using System;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.IO.Compression;
using System.Net;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Windows.Forms;
using System.Collections.Generic;
using System.Web.Script.Serialization;
using System.Reflection;

[assembly: AssemblyTitle("CW Native Beta Updater")]
[assembly: AssemblyVersion("1.0.0.0")]
internal static class BetaUpdater {
    const string ManifestUrl = "https://raw.githubusercontent.com/chrisforj/CW-WinOptimizer/native-engine-3-preview/beta-full-update.json";
    const string ReleaseBase = "https://github.com/chrisforj/CW-WinOptimizer/releases/download/";
    const string UpdateMutex = @"Global\CWNativeBetaFullUpdate";
    const string HostName = "CW-WinOptimizer.exe";
    const string EngineName = "CW-WinOptimizer-2.4.ps1";
    const string IconName = "CW-WinOptimizer-Taskbar.ico";
    static readonly string[] Names = { HostName, EngineName, IconName };
    static string Root { get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), "CW-WinOptimizer-Native-Beta"); } }
    static string Destination(string name) { return name == EngineName ? Path.Combine(Root,"engine",name) : Path.Combine(Root,name); }
    static void CheckPath(string path) {
        if ((File.GetAttributes(path) & FileAttributes.ReparsePoint) != 0) throw new IOException("Unexpected filesystem link.");
    }
    static bool Allowed(Uri uri) {
        return uri.Scheme == "https" && uri.IsDefaultPort && String.IsNullOrEmpty(uri.UserInfo) &&
            (uri.Host == "github.com" || uri.Host == "raw.githubusercontent.com" || uri.Host == "release-assets.githubusercontent.com" || uri.Host == "objects.githubusercontent.com");
    }
    static void Download(string url, Stream output, long limit) {
        Uri uri = new Uri(url);
        for (int redirects=0; redirects<6; redirects++) {
            if (!Allowed(uri)) throw new InvalidDataException("Untrusted update URL.");
            var req = (HttpWebRequest)WebRequest.Create(uri);
            req.AllowAutoRedirect=false; req.Timeout=30000; req.ReadWriteTimeout=30000;
            req.UserAgent="CW-Native-Beta-Updater";
            req.CachePolicy=new System.Net.Cache.RequestCachePolicy(System.Net.Cache.RequestCacheLevel.NoCacheNoStore);
            using (var response=(HttpWebResponse)req.GetResponse()) {
                int status=(int)response.StatusCode;
                if (status>=300 && status<400) {
                    uri=new Uri(uri,response.Headers["Location"]); continue;
                }
                if(status!=200) throw new IOException("Update download failed.");
                using(var input=response.GetResponseStream()) {
                    byte[] buffer=new byte[65536]; int n; long total=0;
                    while((n=input.Read(buffer,0,buffer.Length))>0) {
                        total+=n; if(total>limit) throw new InvalidDataException("Update exceeds allowed size.");
                        output.Write(buffer,0,n);
                    }
                }
                return;
            }
        }
        throw new IOException("Too many download redirects.");
    }
    static string Hex(byte[] value) { return BitConverter.ToString(value).Replace("-","").ToLowerInvariant(); }
    static string Hash(string path) { using(var sha=SHA256.Create()) using(var f=File.OpenRead(path)) return Hex(sha.ComputeHash(f)); }
    static string Blob(string path) {
        byte[] bytes=File.ReadAllBytes(path);
        int skip=bytes.Length>=3&&bytes[0]==239&&bytes[1]==187&&bytes[2]==191?3:0;
        byte[] prefix=Encoding.ASCII.GetBytes("blob "+(bytes.Length-skip).ToString(CultureInfo.InvariantCulture)+"\0");
        using(var sha=SHA1.Create()) { sha.TransformBlock(prefix,0,prefix.Length,prefix,0); sha.TransformFinalBlock(bytes,skip,bytes.Length-skip); return Hex(sha.Hash); }
    }
    static string Field(Dictionary<string,object> m,string name,string pattern) {
        object o; if(!m.TryGetValue(name,out o)||o==null) throw new InvalidDataException("Missing manifest field.");
        string s=Convert.ToString(o,CultureInfo.InvariantCulture);
        if(!Regex.IsMatch(s,@"\A(?:"+pattern+@")\z")) throw new InvalidDataException("Invalid manifest field.");
        return s;
    }
    static void Extract(string archive,string stage) {
        var seen=new HashSet<string>(StringComparer.Ordinal);
        using(var zip=ZipFile.OpenRead(archive)) {
            foreach(var entry in zip.Entries) {
                if(Array.IndexOf(Names,entry.FullName)<0||!seen.Add(entry.FullName)||entry.Length<=0||entry.Length>16777216) throw new InvalidDataException("Unexpected package entry.");
                using(var input=entry.Open()) using(var output=new FileStream(Path.Combine(stage,entry.FullName),FileMode.CreateNew,FileAccess.Write,FileShare.None)) {
                    byte[] buffer=new byte[65536]; int n; long count=0;
                    while((n=input.Read(buffer,0,buffer.Length))>0) { count+=n; if(count>entry.Length||count>16777216) throw new InvalidDataException("Invalid package entry size."); output.Write(buffer,0,n); }
                    if(count!=entry.Length) throw new InvalidDataException("Incomplete package entry.");
                }
            }
        }
        if(seen.Count!=Names.Length) throw new InvalidDataException("Missing package files.");
    }
    static string EngineVersion(string path) {
        string source=File.ReadAllText(path,new UTF8Encoding(false,true));
        if(!Regex.IsMatch(source,@"(?m)^\s*\$script:CWNativeBeta\s*=\s*\$true\s*$")) throw new InvalidDataException("Non-Beta engine.");
        var v=Regex.Match(source,@"(?m)^\s*\$script:Version\s*=\s*'([0-9]+\.[0-9]+\.[0-9]+)'\s*$");
        if(!v.Success) throw new InvalidDataException("Missing engine version.");
        return v.Groups[1].Value;
    }
    static Process Launch(string ready) {
        var start=new ProcessStartInfo(Destination(HostName));
        start.UseShellExecute=false; start.WorkingDirectory=Root;
        start.EnvironmentVariables.Remove("CW_BETA_FULL_READY_EVENT");
        if(ready!=null) start.EnvironmentVariables["CW_BETA_FULL_READY_EVENT"]=ready;
        return Process.Start(start);
    }
    static void Log(string status) {
        try { File.AppendAllText(Path.Combine(Root,"update-status.log"),DateTime.UtcNow.ToString("o")+" | "+status+Environment.NewLine); } catch {}
    }
    static bool OtherInstance() {
        foreach(var p in Process.GetProcessesByName("CW-WinOptimizer")) using(p) {
            try { if(String.Equals(p.MainModule.FileName,Destination(HostName),StringComparison.OrdinalIgnoreCase)) return true; }
            catch { return true; }
        }
        return false;
    }
    static void Apply(string[] args) {
        int pid;
        if(args.Length!=5||args[0]!="--apply"||!Int32.TryParse(args[1],out pid)||pid<=0||
           !Regex.IsMatch(args[2],@"\ALocal\\CWBetaStage-[a-f0-9]{32}\z")||
           !Regex.IsMatch(args[3],@"\A[a-f0-9]{40}\z")||!Regex.IsMatch(args[4],@"\A[0-9]+\.[0-9]+\.[0-9]+\z"))
            throw new ArgumentException("Invalid Beta updater request.");
        string exe=Path.GetFullPath(Assembly.GetExecutingAssembly().Location);
        if(!String.Equals(exe,Path.Combine(Root,"CW-BetaUpdater.exe"),StringComparison.OrdinalIgnoreCase)) throw new InvalidOperationException("Use the installed Beta updater.");
        CheckPath(Root); CheckPath(Path.Combine(Root,"engine")); CheckPath(exe);
        foreach(string name in Names) CheckPath(Destination(name));
        bool created;
        using(var gate=new Mutex(true,UpdateMutex,out created)) {
            if(!created) throw new InvalidOperationException("Another Beta update is active.");
            string stage=null;
            var replaced=new List<string>();
            bool closed=false, keepBackup=false, committed=false, restartOld=false;
            Process child=null;
            try {
                using(var parent=Process.GetProcessById(pid))
                using(var staged=EventWaitHandle.OpenExisting(args[2])) {
                    if(!String.Equals(parent.MainModule.FileName,Destination(HostName),StringComparison.OrdinalIgnoreCase)) throw new InvalidOperationException("Invalid Beta parent process.");
                    string json;
                    using(var ms=new MemoryStream()) { Download(ManifestUrl+"?t="+DateTime.UtcNow.Ticks,ms,16384); json=new UTF8Encoding(false,true).GetString(ms.ToArray()); }
                    var m=new JavaScriptSerializer().Deserialize<Dictionary<string,object>>(json);
                    Field(m,"channel","native-beta");
                    string commit=Field(m,"commit","[a-f0-9]{40}");
                    string blob=Field(m,"blob","[a-f0-9]{40}");
                    string version=Field(m,"version",@"[0-9]+\.[0-9]+\.[0-9]+");
                    string host=Field(m,"hostVersion",@"[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+");
                    string hash=Field(m,"sha256","[a-f0-9]{64}");
                    long size=Int64.Parse(Field(m,"size","[0-9]{1,8}"),CultureInfo.InvariantCulture);
                    if(blob!=args[3]||version!=args[4]||size<=0||size>33554432) throw new InvalidDataException("Beta package is not yet available for the selected update.");
                    if(new Version(version).CompareTo(new Version(EngineVersion(Destination(EngineName))))<0 ||
                       new Version(host).CompareTo(new Version(FileVersionInfo.GetVersionInfo(Destination(HostName)).FileVersion))<0) throw new InvalidDataException("Beta downgrade rejected.");
                    stage=Path.Combine(Root,"update-"+Guid.NewGuid().ToString("N"));
                    Directory.CreateDirectory(stage); CheckPath(stage);
                    string archive=Path.Combine(stage,"package.zip");
                    using(var output=new FileStream(archive,FileMode.CreateNew,FileAccess.Write,FileShare.None)) Download(ReleaseBase+"native-beta-"+commit+"/CW-Native-Beta-Update.zip",output,size);
                    if(new FileInfo(archive).Length!=size||Hash(archive)!=hash) throw new InvalidDataException("Beta package SHA-256 mismatch.");
                    Extract(archive,stage);
                    if(Blob(Path.Combine(stage,EngineName))!=blob||EngineVersion(Path.Combine(stage,EngineName))!=version||
                       FileVersionInfo.GetVersionInfo(Path.Combine(stage,HostName)).FileVersion!=host) throw new InvalidDataException("Beta package identity mismatch.");
                    Log("package verified");
                    staged.Set();
                    if(!parent.WaitForExit(90000)) throw new TimeoutException("Close the Beta window before updating.");
                    closed=true;
                }
                if(OtherInstance()) throw new InvalidOperationException("Close all Native Beta windows before updating.");
                foreach(string name in Names) {
                    CheckPath(Destination(name)); CheckPath(Path.Combine(stage,name));
                    File.Replace(Path.Combine(stage,name),Destination(name),Path.Combine(stage,name+".previous"));
                    replaced.Add(name);
                }
                string readyName=@"Local\CWNativeFullReady-"+Guid.NewGuid().ToString("N");
                using(var ready=new EventWaitHandle(false,EventResetMode.ManualReset,readyName)) {
                    child=Launch(readyName);
                    if(child==null) throw new IOException("Could not start updated Beta.");
                    var deadline=DateTime.UtcNow.AddMinutes(5);
                    while(!child.HasExited&&DateTime.UtcNow<deadline) {
                        if(ready.WaitOne(250)&&!child.HasExited) { committed=true; break; }
                    }
                    if(!committed) throw new IOException("Updated Beta window not confirmed.");
                }
                Log("update confirmed");
            } catch {
                if(closed && replaced.Count>0 && !committed) {
                    if(child!=null&&!child.HasExited) {
                        try { child.Kill(); if(!child.WaitForExit(10000)) keepBackup=true; } catch { keepBackup=true; }
                    }
                    if(!keepBackup) {
                        for(int i=replaced.Count-1;i>=0;i--) {
                            string name=replaced[i];
                            try { File.Replace(Path.Combine(stage,name+".previous"),Destination(name),null); }
                            catch { keepBackup=true; }
                        }
                    }
                    restartOld=!keepBackup;
                    Log(keepBackup?"rollback incomplete; backup preserved":"rollback completed");
                } else if(closed && !committed) restartOld=true;
                throw;
            } finally {
                if(child!=null) child.Dispose();
                if(stage!=null&&!keepBackup) { try { Directory.Delete(stage,true); } catch {} }
                gate.ReleaseMutex();
                if(restartOld&&!OtherInstance()) { try { using(var old=Launch(null)) {} } catch {} }
            }
        }
    }
    static void SelfTest() {
        var m=new JavaScriptSerializer().Deserialize<Dictionary<string,object>>("{\"channel\":\"native-beta\"}");
        if(Field(m,"channel","native-beta")!="native-beta"||Allowed(new Uri("https://example.com/"))) throw new InvalidDataException("Updater validation failed.");
        string dir=Path.Combine(Path.GetTempPath(),"CWBetaTest-"+Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(dir);
        try {
            string zip=Path.Combine(dir,"test.zip"), stage=Path.Combine(dir,"stage");
            Directory.CreateDirectory(stage);
            using(var archive=ZipFile.Open(zip,ZipArchiveMode.Create)) foreach(string name in Names) using(var writer=new StreamWriter(archive.CreateEntry(name).Open())) writer.Write("test");
            Extract(zip,stage);
            foreach(string name in Names) if(File.ReadAllText(Path.Combine(stage,name))!="test") throw new IOException("Extraction test failed.");
            string a=Path.Combine(dir,"old"), b=Path.Combine(dir,"new"), backup=Path.Combine(dir,"backup");
            File.WriteAllText(a,"old"); File.WriteAllText(b,"new"); File.Replace(b,a,backup); File.Replace(backup,a,null);
            if(File.ReadAllText(a)!="old") throw new IOException("Rollback test failed.");
        } finally { Directory.Delete(dir,true); }
    }
    [STAThread] static int Main(string[] args) {
        bool test=args.Length==1&&args[0]=="--self-test";
        try { ServicePointManager.SecurityProtocol = SecurityProtocolType.Tls12; if(test) SelfTest(); else Apply(args); return 0; }
        catch(Exception ex) {
            if(!test) { Log(ex.GetType().Name); MessageBox.Show(ex.Message+"\n\nCW Native Beta", "CW Beta Update",MessageBoxButtons.OK,MessageBoxIcon.Error); }
            return 1;
        }
    }
}
