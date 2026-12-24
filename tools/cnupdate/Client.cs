using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Net;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Windows.Forms;

// Generated Edition constants are supplied by the packaging step. No configurable
// download host or external installer command is accepted from a release.
class Client {
    const string Index = "CN-files.txt";
    const string Site = "https://github.com/bigdogaaa/" + Edition.Repo + "/releases/";
    static readonly StringComparer CI = StringComparer.OrdinalIgnoreCase;
    static Version Parse(string tag) {
        string pattern = Edition.Repo == "PoB_CN" ? @"^\d+\.\d+\.\d+-cn\.\d+\z" : @"^\d+\.\d+\.\d+\z";
        if (!Regex.IsMatch(tag,pattern)) throw new InvalidDataException("版本格式无效");
        return new Version(tag.Replace("-cn.","."));
    }
    static string Hash(Stream file) {
        using (var h=SHA256.Create()) return BitConverter.ToString(h.ComputeHash(file)).Replace("-","").ToLowerInvariant();
    }
    static HttpWebResponse Request(string url) {
        for (int i=0;i<5;i++) {
            var uri=new Uri(url);
            if (uri.Scheme!="https" || !uri.IsDefaultPort || !(uri.Host=="github.com" ||
                uri.Host=="release-assets.githubusercontent.com" || uri.Host=="objects.githubusercontent.com"))
                throw new InvalidDataException("下载地址无效");
            var r=(HttpWebRequest)WebRequest.Create(uri);
            r.UserAgent="PoB-CN-Updater/"+Edition.Current;
            r.AllowAutoRedirect=false;
            r.Timeout=20000; r.ReadWriteTimeout=45000;
            var resp=(HttpWebResponse)r.GetResponse();
            if(resp.StatusCode==HttpStatusCode.OK) return resp;
            using(resp) url=new Uri(uri,resp.Headers["Location"]).AbsoluteUri;
        }
        throw new IOException("重定向次数过多");
    }
    static string Latest() {
        using(var r=Request(Site+"latest")) {
            var u=r.ResponseUri.GetLeftPart(UriPartial.Path);
            if(!u.StartsWith(Site+"tag/v",StringComparison.Ordinal)) throw new IOException("无法读取正式版本");
            var tag=u.Substring((Site+"tag/v").Length);
            return Parse(tag)>Parse(Edition.Current)?tag:null;
        }
    }
    static void Download(string version,string zip) {
        string name=Edition.Repo+"-"+version+"-Update.zip";
        string url=Site+"download/v"+version+"/"+name;
        string expected;
        using(var r=Request(url+".sha256"))
        using(var s=new StreamReader(r.GetResponseStream())) {
            var line=s.ReadLine();
            if(line==null || !Regex.IsMatch(line,@"^[a-f0-9]{64}  "+Regex.Escape(name)+@"\z"))
                throw new InvalidDataException("未找到适用版本的校验值");
            expected=line.Substring(0,64);
        }
        using(var r=Request(url))
        using(var input=r.GetResponseStream())
        using(var output=File.Open(zip,FileMode.CreateNew,FileAccess.ReadWrite,FileShare.None)) {
            int count;var buf=new byte[131072];
            while((count=input.Read(buf,0,buf.Length))>0) {
                if(output.Length>1024L*1024*1024) throw new IOException("更新包超出大小限制");
                output.Write(buf,0,count);
            }
            output.Position=0;
            if(Hash(output)!=expected) throw new InvalidDataException("更新包校验失败");
        }
    }
    static string Safe(string root,string rel) {
        if(String.IsNullOrEmpty(rel)||rel.Contains("\\")||rel.Contains(":")||Path.IsPathRooted(rel))
            throw new InvalidDataException(rel);
        var p=root;
        foreach(var part in rel.Split('/')) {
            if(part.Length==0 || part.TrimEnd(' ','.')!=part || part.IndexOfAny(Path.GetInvalidFileNameChars())>=0 ||
               Regex.IsMatch(part,@"^(Builds|Settings\.xml|Screenshots|SimpleGraphic\.log|private|installed\.cfg|first\.run|imgui\.ini|price-tracker\.json|\.git|.*\.pobcode|.*\.env)$",RegexOptions.IgnoreCase))
                throw new InvalidDataException(rel);
            p=Path.Combine(p,part);
            if((Directory.Exists(p)||File.Exists(p)) && (File.GetAttributes(p)&FileAttributes.ReparsePoint)!=0)
                throw new IOException("跳过链接目录或文件 "+part);
        }
        return p;
    }
    static HashSet<string> Inventory(string root,string version) {
        var rows=File.ReadAllLines(Safe(root,Index));
        if(rows.Length<2 || rows[0]!=Edition.Repo+" "+version) throw new InvalidDataException("版本清单不匹配");
        var set=new HashSet<string>(CI);
        foreach(var rel in rows.Skip(1)) {
            Safe(root,rel);
            if(!set.Add(rel)) throw new InvalidDataException("文件重名");
        }
        if(!set.Add(Index) || !set.Contains(Edition.App) || !set.Contains(Edition.Helper) || !set.Contains(Edition.Launch))
            throw new InvalidDataException("缺少必需文件");
        return set;
    }
    static void Stage(string zip,string stage,string version) {
        var seen=new HashSet<string>(CI);
        long total=0;
        using(var a=ZipFile.OpenRead(zip)) foreach(var e in a.Entries) {
            var dest=Safe(stage,e.FullName);
            total+=e.Length;
            if(!seen.Add(e.FullName)||seen.Count>20000||total>3L*1024*1024*1024) throw new InvalidDataException("更新包内容无效");
            Directory.CreateDirectory(Path.GetDirectoryName(dest));
            e.ExtractToFile(dest);
        }
        if(!seen.SetEquals(Inventory(stage,version))) throw new InvalidDataException("更新文件清单不匹配");
    }
    static void Move(string src,string dst) {
        Directory.CreateDirectory(Path.GetDirectoryName(dst));
        File.Move(src,dst);
    }
    static void Apply(string root,string stage,string backup,string version) {
        var old=Inventory(root,Edition.Current);
        var next=Inventory(stage,version);
        foreach(var file in next)
            if(!old.Contains(file)&&File.Exists(Safe(root,file))) throw new IOException("同名自定义文件 "+file);
        var saved=new Stack<string>();var put=new Stack<string>();
        try {
            foreach(var file in old.OrderBy(f=>f==Edition.App?0:1)) {
                var p=Safe(root,file);
                if(File.Exists(p)) { Move(p,Safe(backup,file));saved.Push(file); }
            }
            foreach(var file in next.OrderBy(f=>f==Edition.App?1:0)) {
                Move(Safe(stage,file),Safe(root,file));put.Push(file);
            }
        } catch {
            foreach(var file in put) Move(Safe(root,file),Safe(stage,file));
            foreach(var file in saved) Move(Safe(backup,file),Safe(root,file));
            throw;
        }
    }
    static void Show(string s) {MessageBox.Show(s,Edition.Repo,MessageBoxButtons.OK,MessageBoxIcon.Information);}
    [STAThread] static int Main(string[] args) {
        bool manual=args.Length==1 && args[0]=="manual";
        bool report=manual;
        string work=null;
        try {
            ServicePointManager.SecurityProtocol=SecurityProtocolType.Tls12;
            if(args.Length==1 && args[0]=="--probe") {Console.WriteLine(Latest()??"current");return 0;}
            if(args.Length==1 && args[0]=="--self-test") {Test();Console.WriteLine("OK");return 0;}
            string root=Path.GetFullPath(Path.Combine(AppDomain.CurrentDomain.BaseDirectory,Edition.Parent));
            string exe=Path.GetFullPath(Path.Combine(root,Edition.App));
            if(!File.Exists(exe))return 2;
            bool created;
            using(var mutex=new Mutex(true,@"Local\CNUpdate_"+Edition.Repo,out created)) {
                if(!created) {if(manual)Show("正在检查或安装更新。");return 0;}
                var stamp=Path.Combine(root,".cn-last-check");
                if(!manual && (File.Exists(Path.Combine(root,".cn-no-auto")) ||
                    DateTime.UtcNow-File.GetLastWriteTimeUtc(stamp)<TimeSpan.FromHours(12))) return 0;
                var version=Latest();
                if(version==null){
                    if(manual)Show("当前已是最新中文版 "+Edition.Current);
                    File.WriteAllText(stamp,Edition.Current);
                    return 0;
                }
                report=true;
                if(MessageBox.Show("发现新版 "+version+"（当前 "+Edition.Current+"）\n包含计算引擎、汉化和 MCP。现在下载并在退出后安装吗？\n请保存构筑，完成下载后关闭程序和相关 MCP 服务。",
                    Edition.Repo,MessageBoxButtons.YesNo,MessageBoxIcon.Question)!=DialogResult.Yes) {
                    File.WriteAllText(stamp,Edition.Current);return 0;
                }
                work=Path.Combine(root,".cn-update-"+Guid.NewGuid().ToString("N"));
                Directory.CreateDirectory(work);
                var zip=Path.Combine(work,"release.zip");var stage=Path.Combine(work,"stage");
                var backup=Path.Combine(work,"previous");
                Download(version,zip); Stage(zip,stage,version);
                Show("更新已校验。保存后正常退出程序即可安装。请等安装完成提示后再打开。");
                var deadline=DateTime.UtcNow.AddHours(12);
                while(true) {
                    try {using(File.Open(exe,FileMode.Open,FileAccess.ReadWrite,FileShare.None)){} break;}
                    catch(IOException) {if(DateTime.UtcNow>deadline)throw;Thread.Sleep(1500);}
                }
                Apply(root,stage,backup,version);
                Show("已更新到 "+version+"，可以重新打开程序。");
                return 0;
            }
        } catch(Exception ex) {
            if(args.Length==1 && args[0].StartsWith("--"))throw;
            if(report)Show("更新未完成。"+ex.Message+(work==null?"":"\n更新目录 "+work));
            return 1;
        } finally {
            if(work!=null && Directory.Exists(work)) {
                try {
                    var prev=Path.Combine(work,"previous");
                    if(!Directory.Exists(prev)||!Directory.EnumerateFiles(prev,"*",SearchOption.AllDirectories).Any())
                        Directory.Delete(work,true);
                    else File.Delete(Path.Combine(work,"release.zip"));
                } catch(IOException){} catch(UnauthorizedAccessException){}
            }
        }
    }
    static void Test() {
        var root=Directory.CreateDirectory(Path.Combine(Path.GetTempPath(),Guid.NewGuid().ToString("N"))).FullName;
        try {
            var stage=Path.Combine(root,"new");var back=Path.Combine(root,"old");string v="99.0.0"+(Edition.Repo=="PoB_CN"?"-cn.1":"");
            if(Parse(v)<=Parse(Edition.Current))throw new Exception();
            foreach(string bad in new[]{"../a","Settings.xml","Builds/a","D:/a","a\\b","x/../z","a. /q"}) {
                try {Safe(root,bad);throw new Exception("unsafe");}catch(InvalidDataException){}
            }
            var list=new[]{Edition.App,Edition.Helper,Edition.Launch,"obsolete"};
            foreach(var p in new[]{root,stage}) {
                Directory.CreateDirectory(p);
                File.WriteAllLines(Path.Combine(p,Index),new[]{Edition.Repo+" "+(p==root?Edition.Current:v)}.Concat(list));
                foreach(var n in list){var f=Safe(p,n);Directory.CreateDirectory(Path.GetDirectoryName(f));File.WriteAllText(f,p);}
            }
            File.WriteAllText(Path.Combine(root,"Settings.xml"),"user");
            var broken=Safe(stage,Edition.Launch);File.Delete(broken);
            try {Apply(root,stage,back,v);throw new Exception("rollback missing");}catch(FileNotFoundException){}
            foreach(var f in list) if(File.ReadAllText(Safe(root,f))!=root)throw new Exception("rollback");
            File.WriteAllText(broken,stage);
            File.WriteAllLines(Path.Combine(stage,Index),File.ReadAllLines(Path.Combine(stage,Index)).Take(4));
            Apply(root,stage,back,v);
            if(File.Exists(Path.Combine(root,"obsolete"))||File.ReadAllText(Path.Combine(root,"Settings.xml"))!="user" ||
               File.ReadAllText(Safe(root,Edition.App))!=stage)throw new Exception("update");
        } finally {Directory.Delete(root,true);}
    }
}
