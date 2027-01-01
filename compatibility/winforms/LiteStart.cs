using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Windows.Forms;

// Loaded only by the isolated SP16 executable's CLR configuration.
public sealed class LiteStart : AppDomainManager {
    static System.Threading.Timer scan;
    static int busy;
    static void Log(string s) { Console.Error.WriteLine("LiteStart: " + s); }
    public override void InitializeNewDomain(AppDomainSetup setup) {
        base.InitializeNewDomain(setup);
        if (!AppDomain.CurrentDomain.IsDefaultAppDomain()) return;
        Log("ready");
        // CLR records method order, not network documents. A missing profile is OK.
        if (Environment.GetEnvironmentVariable("VISSIM_LITE_JIT")=="1") {
            try {
                string path=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"VissimLite","SP16");
                Directory.CreateDirectory(path);
                System.Runtime.ProfileOptimization.SetProfileRoot(path);
                System.Runtime.ProfileOptimization.StartProfile("startup.prof");
                Log("CLR profile enabled");
            } catch(Exception ex) { Log("CLR profile skipped: "+ex.Message); }
        }
        scan = new System.Threading.Timer(FindWindow, null, 1000, 250);
    }
    static void FindWindow(object state) {
        if (System.Threading.Interlocked.Exchange(ref busy,1)!=0) return;
        try {
            foreach (Form f in Application.OpenForms) {
                if (!f.IsHandleCreated || f.IsDisposed) continue;
                f.BeginInvoke((MethodInvoker)delegate {
                    try {
                        if (scan==null || f.IsDisposed || f.GetType().FullName!="VISSIMDialogs.HauptFenster" || !f.Text.Contains("PTV Vissim 2025 (SP 16) - ")) return;
                        scan.Dispose(); scan=null;
                        Log("main " + f.GetType().FullName);
                        english=f.Text.EndsWith("Training version",StringComparison.OrdinalIgnoreCase) || f.Text.IndexOf("Student",StringComparison.OrdinalIgnoreCase)>=0;
                        Watch(f);
                        if (Environment.GetEnvironmentVariable("VISSIM_FIT_NETWORK")=="1") FitOnOpen(f);
                        Position(f);
                        // A startup .layx may restore old 1x bounds after the first
                        // placement. Recheck once after the network title appears.
                        if (!String.IsNullOrEmpty(Environment.GetEnvironmentVariable("VISSIM_TARGET_CENTER")) &&
                            f.Text.IndexOf(".inpx - ",StringComparison.OrdinalIgnoreCase)<0) {
                            EventHandler loaded=null;
                            loaded=delegate {
                                if(f.Text.IndexOf(".inpx - ",StringComparison.OrdinalIgnoreCase)<0) return;
                                f.TextChanged-=loaded;
                                Position(f);
                            };
                            f.TextChanged+=loaded;
                        }
                        MonitorScreens(f);
                    } catch(Exception ex) { Log(ex.Message); }
                });
            }
        } catch(InvalidOperationException) { /* window closed during enumeration */ }
        finally { System.Threading.Interlocked.Exchange(ref busy,0); }
    }
    static bool english;
    // SP16 reuses the editor when opening another file. Wait for the real
    // editor tab, not the hidden overview map or the start page.
    static void FitOnOpen(Form form) {
        string document=null;
        var timer=new System.Windows.Forms.Timer { Interval=300 };
        int attempts=0, stable=0;
        Size size=Size.Empty;
        Action opened=delegate {
            int end=form.Text.IndexOf(".inpx - ",StringComparison.OrdinalIgnoreCase);
            if(end<0) { timer.Stop(); document=null; return; }
            string name=form.Text.Substring(0,end).TrimStart('*').TrimEnd();
            if(name==document) return;
            document=name; attempts=stable=0; size=Size.Empty;
            timer.Start();
        };
        timer.Tick+=delegate {
            try {
                if(!form.Visible || !form.Enabled || form.WindowState==FormWindowState.Minimized) return;
                foreach(Control editor in form.Controls.Find("NetEditorWindowControl",true)) {
                    if(editor.GetType().Name!="NetEditorControl" || !editor.Visible || editor.Width<100 || editor.Height<100) continue;
                    if(++attempts>20) { timer.Stop(); return; }
                    if(Control.MouseButtons!=MouseButtons.None) { timer.Stop(); return; }
                    // The hidden tab still has its design dimensions when activated.
                    // Let WinForms resize the native viewport before computing extents.
                    if(size!=editor.ClientSize) { size=editor.ClientSize; stable=0; return; }
                    if(++stable<3) return;
                    foreach(Control child in editor.Controls.Find("mToolStripMenu",true)) {
                        var strip=child as ToolStrip;
                        if(strip==null || !strip.Visible) continue;
                        var fit=strip.Items["mToolStripButtonEntireNetwork"] as ToolStripButton;
                        if(fit==null || !fit.Enabled || !fit.Available) continue;
                        timer.Stop();
                        fit.PerformClick();
                        Log("fit entire network "+size);
                        return;
                    }
                }
            } catch(Exception ex) {timer.Stop();Log("fit: "+ex.Message);}
        };
        form.TextChanged+=delegate {opened();};
        form.FormClosed+=delegate {timer.Dispose();};
        opened();
    }
    static void MonitorScreens(Form f) {
        var file=Environment.GetEnvironmentVariable("VISSIM_ACTIVE_SCREENS");
        if (String.IsNullOrEmpty(file)) {
            file=Path.GetFullPath(Path.Combine(AppDomain.CurrentDomain.BaseDirectory,@"..\..\..\logs\active-screens.txt"));
            if (!File.Exists(file)) return;
        }
        var timer=new System.Windows.Forms.Timer(); timer.Interval=2500;
        f.FormClosed+=delegate {timer.Dispose();};
        timer.Tick+=delegate {
            if(!f.Visible || !f.Enabled || !IsWindowEnabled(f.Handle) || f.WindowState==FormWindowState.Minimized || Control.MouseButtons!=MouseButtons.None) return;
            try {
                var first=Rectangle.Empty;
                var title=new Rectangle(f.Left,f.Top,f.Width,56);
                foreach(string row in File.ReadAllLines(file)) {
                    var r=Array.ConvertAll(row.Split(','),Int32.Parse);
                    if(r.Length!=4 || r[2]<320 || r[3]<200) return;
                    var screen=new Rectangle(r[0],r[1],r[2],r[3]);
                    if(first.IsEmpty) first=screen;
                    var overlap=Rectangle.Intersect(title,screen);
                    if(overlap.Width>=120 && overlap.Height>=10) return;
                }
                if(first.IsEmpty) return;
                f.WindowState=FormWindowState.Normal;
                first.Inflate(-16,-16);f.Bounds=first;
                Log("recovered offscreen window "+f.Bounds);
            } catch(IOException) {} catch(FormatException) {} catch(Exception ex) {timer.Stop();Log(ex.Message);}
        };
        timer.Start();
    }
    [System.Runtime.InteropServices.DllImport("user32.dll")]
    static extern bool IsWindowEnabled(IntPtr window);
    static void Position(Form f) {
        string value=Environment.GetEnvironmentVariable("VISSIM_TARGET_CENTER");
        if (String.IsNullOrEmpty(value)) return;
        string[] xy=value.Split(','); int x,y;
        if(xy.Length!=2 || !Int32.TryParse(xy[0],out x) || !Int32.TryParse(xy[1],out y)) return;
        var delay=new System.Windows.Forms.Timer(); delay.Interval=1300;
        delay.Tick+=delegate {
            // SP16 resumes restoring the saved bounds after its modal prompt.
            // WinForms Enabled alone misses windows disabled by a native dialog.
            if(!f.IsDisposed && f.IsHandleCreated && !IsWindowEnabled(f.Handle)) return;
            delay.Stop();delay.Dispose();
            try {
                if(f.IsDisposed || !f.Visible || f.WindowState==FormWindowState.Minimized) return;
                foreach(Screen s in Screen.AllScreens) {
                    Log("screen "+s.Bounds+" work "+s.WorkingArea);
                    if(!s.Bounds.Contains(x,y)) continue;
                    var a=s.WorkingArea;
                    if(a.Width<800 || a.Height<600) return;
                    if(Screen.FromControl(f).Bounds==s.Bounds && a.IntersectsWith(f.Bounds)) {
                        if(f.WindowState==FormWindowState.Normal && f.Width<Math.Min(960,a.Width*2/3)) f.WindowState=FormWindowState.Maximized;
                        return;
                    }
                    bool max=f.WindowState==FormWindowState.Maximized;
                    f.WindowState=FormWindowState.Normal;
                    int w=Math.Min(a.Width,f.Width), h=Math.Min(a.Height,f.Height);
                    f.Bounds=new Rectangle(a.Left+(a.Width-w)/2,a.Top+(a.Height-h)/2,w,h);
                    if(max || w<Math.Min(960,a.Width*2/3)) f.WindowState=FormWindowState.Maximized;
                    Log("placed "+f.Bounds);return;
                }
            } catch(Exception ex) {Log("display: "+ex.Message);}
        };
        delay.Start();
    }
    static void Added(object sender, ControlEventArgs e) {
        try { Watch(e.Control); } catch(Exception ex) { Log(ex.Message); }
    }
    static void Watch(Control c) {
        if (c==null || c.IsDisposed || c is Cover) return;
        if (c.GetType().Name=="StartPageControl") {
            Install(c); return;
        }
        c.ControlAdded-=Added; c.ControlAdded+=Added;
        if (c.HasChildren) foreach(Control child in c.Controls) Watch(child);
    }
    static void Install(Control page) {
        if(!english) {
            var labels=new System.Windows.Forms.Timer();int tries=0;labels.Interval=1200;
            labels.Tick+=delegate {
                if(page.IsDisposed || ++tries>12) {labels.Dispose();return;}
                try { TranslateLinks(page); } catch(Exception ex) {Log(ex.Message);labels.Dispose();}
            };
            labels.Start();
        }
        foreach(Control child in page.Controls) {
            TableLayoutPanel layout=child as TableLayoutPanel;
            if (layout==null) continue;
            Control old=layout.GetControlFromPosition(1,0);
            if (old==null || old.GetType().Name!="WebView2BrowserControl") continue;
            var cover=new Cover();
            layout.SuspendLayout();
            try {
                layout.Controls.Remove(old);
                layout.Controls.Add(cover,1,0);
                page.Disposed+=delegate { old.Dispose(); };
                Log("replaced start page column");
            } catch { cover.Dispose(); layout.Controls.Add(old,1,0); throw; }
            finally { layout.ResumeLayout(true); }
            return;
        }
    }
    // SupportListButton paints a read-only ISupportItem.Label. Leave the original
    // object, URL, invocation and mouse handling intact. Only redraw the caption.
    sealed class Caption : NativeWindow {
        readonly Control button; readonly string label;
        public Caption(Control c,string text) {
            button=c;label=text;AssignHandle(c.Handle);c.AccessibleName=text;
            c.HandleCreated+=delegate {if(Handle==IntPtr.Zero) AssignHandle(c.Handle);};
            c.Invalidate();
        }
        protected override void WndProc(ref Message m) {
            base.WndProc(ref m);
            if(m.Msg!=15 || button.IsDisposed || !button.IsHandleCreated) return;
            try {
                using(var g=button.CreateGraphics()) {
                    int left=(int)(button.Height*.74f);
                    var box=new Rectangle(left,4,button.Width-left-6,button.Height-8);
                    if(box.Width<=0 || box.Height<=0) return;
                    using(var fill=new SolidBrush(button.BackColor))g.FillRectangle(fill,box);
                    TextRenderer.DrawText(g,label,button.Font,box,button.ForeColor,TextFormatFlags.Left|TextFormatFlags.VerticalCenter|TextFormatFlags.SingleLine|TextFormatFlags.EndEllipsis);
                }
            } catch(Exception) { /* Original control remains usable during disposal. */ }
        }
    }
    static readonly System.Runtime.CompilerServices.ConditionalWeakTable<Control,Caption> captions=new System.Runtime.CompilerServices.ConditionalWeakTable<Control,Caption>();
    static void TranslateLinks(Control c) {
        if(c.GetType().Name=="SupportListButton" && c.IsHandleCreated) {
            Caption existing;if(captions.TryGetValue(c,out existing))return;
            var prop=c.GetType().GetProperty("SupportItem",System.Reflection.BindingFlags.Public|System.Reflection.BindingFlags.NonPublic|System.Reflection.BindingFlags.Instance);
            object item=prop==null?null:prop.GetValue(c,null);
            if(item==null)return;
            foreach(Type t in item.GetType().GetInterfaces()) if(t.Name=="ISupportItem") {
                string value=Convert.ToString(t.GetProperty("Label").GetValue(item,null)).Trim();
                string text=null;
                if(value=="FAQs" || value=="FAQ")text="常见问题";
                if(value=="Companion")text="智能助手（Companion）";
                if(value.StartsWith("PTV Vissim") && value.EndsWith("帮助"))text="PTV Vissim 帮助";
                if(text!=null) {captions.Add(c,new Caption(c,text));Log("support caption "+text);}
                break;
            }
        }
        if(c.HasChildren) foreach(Control child in c.Controls) TranslateLinks(child);
    }
    sealed class Cover : Control {
        readonly Image city;
        public Cover() {
            Dock=DockStyle.Fill; Margin=Padding.Empty; TabStop=false;
            DoubleBuffered=true; ResizeRedraw=true; BackColor=Color.White;
            string file=Path.Combine(AppDomain.CurrentDomain.BaseDirectory,@"..\Data\StartPage\Image\background-vissim.png");
            if(File.Exists(file)) using(var img=Image.FromFile(file)) city=new Bitmap(img);
        }
        protected override void Dispose(bool disposing) {
            if(disposing && city!=null) city.Dispose(); base.Dispose(disposing);
        }
        protected override void OnPaint(PaintEventArgs e) {
            int w=Width,h=Height; if(w<10 || h<10) return;
            Graphics g=e.Graphics;
            if(city!=null) {
                float z=Math.Max((float)w/city.Width,(float)h/city.Height);
                float a=z*city.Width,b=z*city.Height;
                g.DrawImage(city,(w-a)/2,(h-b)/2,a,b);
            }
            float u=Math.Min(Math.Min(w/840f,h/530f),g.DpiX/96f*1.2f);
            if(u<0.2f)return;
            g.TranslateTransform(w*.5f,h*.36f);g.ScaleTransform(u,u);
            using(var ink=new SolidBrush(Color.FromArgb(21,32,76)))
            using(var accent=new SolidBrush(Color.FromArgb(223,38,62)))
            using(var title=new Font("Segoe UI",48,FontStyle.Bold,GraphicsUnit.Pixel))
            using(var version=new Font("Microsoft YaHei",21,FontStyle.Regular,GraphicsUnit.Pixel))
            using(var center=new StringFormat {Alignment=StringAlignment.Center,LineAlignment=StringAlignment.Center}) {
                g.FillRectangle(accent,-22,-59,44,4);
                g.DrawString("PTV Vissim 2025",title,ink,0,-7,center);
                g.DrawString(english ? "Training version    /    SP 16" : "学生版    /    SP 16",version,ink,0,50,center);
            }
        }
    }
}
