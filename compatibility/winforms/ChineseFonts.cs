// .NET Framework 4.x, x64. This utility runs only inside the project Wine prefix.
using System;
using System.Drawing;
using System.Linq;
using System.Text;
using Microsoft.Win32;

class ChineseFonts {
    const string nt = @"Software\Microsoft\Windows NT\CurrentVersion\";
    const string desktop = @"Control Panel\Desktop";
    const string face = "PingFang SC";
    const string backup = @"Software\VissimMac\OriginalFonts";
    static bool restore;
    static void Change(RegistryKey root, string key, string name, object value, RegistryValueKind kind) {
        string path = backup + "\\" + (root==Registry.CurrentUser ? "User" : "Machine") + "\\" + key;
        using (var orig = Registry.CurrentUser.CreateSubKey(path))
        using (var target = root.CreateSubKey(key)) {
            if (restore) {
                if (orig.GetValue("missing:"+name)!=null) target.DeleteValue(name,false);
                else if (orig.GetValue(name)!=null) target.SetValue(name,orig.GetValue(name),orig.GetValueKind(name));
                return;
            }
            if (orig.GetValue(name)==null && orig.GetValue("missing:"+name)==null) {
                object old = target.GetValue(name);
                if (old==null) orig.SetValue("missing:"+name,1);
                else orig.SetValue(name,old,target.GetValueKind(name));
            }
            target.SetValue(name,value,kind);
        }
    }
    static int Main(string[] args) {
        restore = args.Length==1 && args[0]=="restore";
        if (!restore) {
            using (var font = new Font(face,9)) {
                if (font.Name!=face) {
                    Console.Error.WriteLine("PingFang SC not available through GDI+. Check the host font and patched Wine.");
                    return 1;
                }
            }
        }
        var user = Registry.CurrentUser;
        var machine = Registry.LocalMachine;
        // Remove only the direct Latin aliases written by earlier community builds.
        // Preserve the original Latin face and use FontLink for missing Han glyphs.
        if (!restore) using (var aliases=user.CreateSubKey(@"Software\Wine\Fonts\Replacements")) {
            foreach (string name in new[]{"Tahoma","Microsoft Sans Serif","Arial"})
                if (String.Equals(aliases.GetValue(name) as string,face,StringComparison.OrdinalIgnoreCase))
                    aliases.DeleteValue(name,false);
        }
        string link = nt + @"FontLink\SystemLink";
        using (var links = machine.CreateSubKey(link)) {
            foreach (string name in new[]{"Tahoma","Microsoft Sans Serif","Arial","Segoe UI","MS Sans Serif"}) {
                string[] old = links.GetValue(name) as string[] ?? new string[0];
                var combined = new[]{"PingFang.ttc,PingFang SC","Arial Unicode.ttf,Arial Unicode MS"}
                    .Concat(old).Distinct(StringComparer.OrdinalIgnoreCase).ToArray();
                Change(machine,link,name,combined,RegistryValueKind.MultiString);
            }
        }
        foreach (string name in new[]{"MenuFont","MessageFont","IconFont","StatusFont","CaptionFont","SmCaptionFont"}) {
            // LOGFONTW: positive height in WindowMetrics is in points; Wine scales for DPI.
            byte[] lf = new byte[92];
            lf[0] = (byte)(name=="CaptionFont" ? 10 : 9);
            BitConverter.GetBytes(400).CopyTo(lf,16);
            lf[23]=1; lf[26]=4; // DEFAULT_CHARSET, ANTIALIASED_QUALITY
            Encoding.Unicode.GetBytes(face).CopyTo(lf,28);
            Change(user,desktop+@"\WindowMetrics",name,lf,RegistryValueKind.Binary);
        }
        foreach (string name in new[]{"MS Shell Dlg","MS Shell Dlg 2"})
            Change(machine,nt+"FontSubstitutes",name,face,RegistryValueKind.String);
        foreach (string name in new[]{"Segoe UI","Microsoft YaHei UI","Microsoft YaHei","SimSun","SimHei","微软雅黑","宋体","黑体"})
            Change(user,@"Software\Wine\Fonts\Replacements",name,face,RegistryValueKind.String);
        Change(user,desktop,"FontSmoothing","2",RegistryValueKind.String);
        Change(user,desktop,"FontSmoothingType",1,RegistryValueKind.DWord);
        Console.WriteLine(restore ? "Original font settings restored." : "Applied PingFang SC menu, dialog and fallback settings.");
        return 0;
    }
}
