using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text.RegularExpressions;
using System.Security.Cryptography;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;
using Microsoft.Win32;

namespace Kedit.SafeCopy {
 internal enum CopyKind { New, Replace, Newer, Skip }
 internal sealed class FileState {
  internal long Length, Ticks;
  internal FileAttributes Attributes;
  internal static FileState Read(string path) {
   if(!File.Exists(path))return null;
   var file=new FileInfo(path);
   return new FileState { Length=file.Length,Ticks=file.LastWriteTimeUtc.Ticks,Attributes=file.Attributes };
  }
  internal bool Same(FileState other) { return other!=null&&Length==other.Length&&Ticks==other.Ticks&&Attributes==other.Attributes; }
 }
 internal sealed class CopyEntry {
  internal string Source,Target,Relative;
  internal CopyKind Kind;
  internal FileState BeforeSource,BeforeTarget;
  internal bool Checked,SuppressCopy,ForceCopy;
 }
 internal sealed class CopyJob {
  internal string Source,Target;
  internal readonly List<string> Names=new List<string>();
  internal readonly List<string> Excluded=new List<string>();
  internal bool Folder;
 }
 internal sealed class CopyPlan {
  internal string Destination;
  internal readonly List<CopyEntry> Entries=new List<CopyEntry>();
  internal readonly List<CopyJob> Jobs=new List<CopyJob>();
  internal int NewDirectories;
  internal readonly HashSet<string> SourcePaths=new HashSet<string>(StringComparer.OrdinalIgnoreCase);
  internal int Count(CopyKind kind) { return Entries.Count(e=>e.Kind==kind); }
 }
 internal sealed class CopyReport {
  internal readonly List<Tuple<CopyEntry,string>> Results=new List<Tuple<CopyEntry,string>>();
  internal string Error;
  internal bool Cancelled;
 }
 internal static class CopyEngine {
  internal static readonly string LogDirectory=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"Kedit","Robocopy");
  internal static string Full(string path) { string full=Path.GetFullPath(path);return full==Path.GetPathRoot(full)?full:full.TrimEnd(Path.DirectorySeparatorChar); }
  internal static bool Inside(string path,string parent) { return path.Equals(parent,StringComparison.OrdinalIgnoreCase)||path.StartsWith(parent.TrimEnd('\\')+"\\",StringComparison.OrdinalIgnoreCase); }
  internal static void NoLinks(string path) {
   string current=Path.GetFullPath(path);
   while(!string.IsNullOrEmpty(current)) {
    if(File.Exists(current)||Directory.Exists(current)) {
     if((File.GetAttributes(current)&FileAttributes.ReparsePoint)!=0)throw new InvalidOperationException("路径包含链接或联接点："+current);
    }
    string parent=Path.GetDirectoryName(current.TrimEnd('\\'));
    if(string.IsNullOrEmpty(parent)||parent==current)break;
    current=parent;
   }
  }
  static IEnumerable<FileSystemInfo> Walk(string root) {
   var stack=new Stack<DirectoryInfo>();stack.Push(new DirectoryInfo(root));
   while(stack.Count>0) {
    var folder=stack.Pop();
    foreach(var child in folder.GetFileSystemInfos()) {
     if((child.Attributes&FileAttributes.ReparsePoint)!=0)throw new InvalidOperationException("目录含链接或联接点："+child.FullName);
     yield return child;
     var sub=child as DirectoryInfo;if(sub!=null)stack.Push(sub);
    }
   }
  }
  internal static CopyPlan Plan(IEnumerable<string> sourcePaths,string destination) {
   if(!Directory.Exists(destination))throw new InvalidOperationException("目标文件夹不存在。");
   destination=Full(destination);NoLinks(destination);
   var plan=new CopyPlan { Destination=destination };
   var names=new HashSet<string>(StringComparer.OrdinalIgnoreCase);
   var fileJobs=new Dictionary<string,CopyJob>(StringComparer.OrdinalIgnoreCase);
   foreach(string original in sourcePaths) {
    string source=Full(original);
    if(!File.Exists(source)&&!Directory.Exists(source))throw new InvalidOperationException("源项目不存在："+source);
    NoLinks(source);
    string name=Path.GetFileName(source.TrimEnd('\\'));
    string target=Path.Combine(destination,name);
    if(!names.Add(target))throw new InvalidOperationException("多个源项目指向同名目标："+name);
    if(Inside(destination,source)||Inside(source,destination))throw new InvalidOperationException("源和目标路径重叠："+source);
    NoLinks(target);
    bool folder=Directory.Exists(source);
    if((folder&&File.Exists(target))||(!folder&&Directory.Exists(target)))throw new InvalidOperationException("同名文件与文件夹冲突："+target);
    if(folder) {
     if(!Directory.Exists(target))plan.NewDirectories++;
     else foreach(var existing in Walk(target)) { /* Validate links before Robocopy traverses the target. */ }
     plan.Jobs.Add(new CopyJob { Source=source,Target=target,Folder=true });
     foreach(var child in Walk(source)) {
      plan.SourcePaths.Add(child.FullName);
      string relative=child.FullName.Substring(source.TrimEnd('\\').Length).TrimStart('\\');
      string childTarget=Path.Combine(target,relative);
      if(child is DirectoryInfo) {
       if(File.Exists(childTarget))throw new InvalidOperationException("目标有同名文件："+childTarget);
       if(!Directory.Exists(childTarget))plan.NewDirectories++;
      } else {
       if(Directory.Exists(childTarget))throw new InvalidOperationException("目标有同名文件夹："+childTarget);
       AddEntry(plan,child.FullName,childTarget);
      }
     }
    } else {
     string parent=Path.GetDirectoryName(source);
     CopyJob job;
     if(!fileJobs.TryGetValue(parent,out job)) {
      job=new CopyJob { Source=parent,Target=destination,Folder=false };fileJobs.Add(parent,job);plan.Jobs.Add(job);
     }
     job.Names.Add(Path.GetFileName(source));AddEntry(plan,source,target);
    }
   }
   return plan;
  }
  static void AddEntry(CopyPlan plan,string source,string target) {
   var s=FileState.Read(source);if(s==null)throw new IOException("源文件在预览期间消失："+source);
   var d=FileState.Read(target);
   bool sameMetadata=d!=null&&s.Same(d);
   bool sameContent=sameMetadata&&Hash(source,CancellationToken.None)==Hash(target,CancellationToken.None);
   var kind=d==null?CopyKind.New:sameContent?CopyKind.Skip:d.Ticks>s.Ticks?CopyKind.Newer:CopyKind.Replace;
   plan.Entries.Add(new CopyEntry { Source=source,Target=target,Relative=target.Substring(plan.Destination.TrimEnd('\\').Length).TrimStart('\\'),Kind=kind,BeforeSource=s,BeforeTarget=d,ForceCopy=sameMetadata&&!sameContent });
  }
  internal static void RefreshCompared(CopyEntry entry) {
   var source=FileState.Read(entry.Source);
   if(source==null)throw new IOException("源文件已不存在，请重新预览："+entry.Relative);
   var target=FileState.Read(entry.Target);
   bool sameContent=target!=null&&source.Length==target.Length&&Hash(entry.Source,CancellationToken.None)==Hash(entry.Target,CancellationToken.None);
   entry.Kind=target==null?CopyKind.New:sameContent?CopyKind.Skip:target.Ticks>source.Ticks?CopyKind.Newer:CopyKind.Replace;
   entry.SuppressCopy=entry.Kind==CopyKind.Skip&&!source.Same(target);
   entry.ForceCopy=target!=null&&source.Same(target)&&!sameContent;
   entry.BeforeSource=source;entry.BeforeTarget=target;entry.Checked=false;
  }
  internal static void SyncExclusions(CopyPlan plan) {
   foreach(var job in plan.Jobs)job.Excluded.Clear();
   foreach(var entry in plan.Entries.Where(e=>e.SuppressCopy||e.ForceCopy)) {
    var job=plan.Jobs.FirstOrDefault(j=>j.Folder?Inside(entry.Source,j.Source):j.Source.Equals(Path.GetDirectoryName(entry.Source),StringComparison.OrdinalIgnoreCase)&&j.Names.Contains(Path.GetFileName(entry.Source),StringComparer.OrdinalIgnoreCase));
    if(job!=null)job.Excluded.Add(entry.Source);
   }
  }
  internal static void Recheck(CopyPlan plan) {
   NoLinks(plan.Destination);
   foreach(var job in plan.Jobs) {
    NoLinks(job.Source);NoLinks(job.Target);
    if(job.Folder) {
     var current=new HashSet<string>(Walk(job.Source).Select(item=>item.FullName),StringComparer.OrdinalIgnoreCase);
     var planned=new HashSet<string>(plan.SourcePaths.Where(path=>Inside(path,job.Source)),StringComparer.OrdinalIgnoreCase);
     if(!current.SetEquals(planned))throw new IOException("源文件清单已变化，请重新预览："+job.Source);
     if(Directory.Exists(job.Target))foreach(var existing in Walk(job.Target)) { }
    }
   }
   foreach(var entry in plan.Entries) {
    NoLinks(entry.Source);NoLinks(entry.Target);
    if(Directory.Exists(entry.Target))throw new IOException("目标路径已变成文件夹，请重新预览："+entry.Target);
    if(!entry.BeforeSource.Same(FileState.Read(entry.Source)))throw new IOException("源文件已变化，请重新预览："+entry.Source);
    var now=FileState.Read(entry.Target);
    if(entry.BeforeTarget==null?now!=null:!entry.BeforeTarget.Same(now))throw new IOException("目标文件已变化，请重新预览："+entry.Target);
   }
  }
  static string Q(string value) { if(value.IndexOf('"')>=0)throw new InvalidOperationException("路径包含不支持的引号。");return "\""+(value.EndsWith("\\")?value+".":value)+"\""; }
  internal static int Robo(CopyJob job,bool preview,bool older,string log,CancellationToken token,bool force=false) {
   string args=Q(job.Source)+" "+Q(job.Target);
   foreach(string name in job.Names)args+=" "+Q(name);
   if(job.Folder)args+=" /E";
   if(job.Excluded.Count>0){args+=" /XF";foreach(string path in job.Excluded)args+=" "+Q(path);}
   args+=" /XJ /R:1 /W:1 /MT:16 /COPY:DAT /DCOPY:DA /NP /UNILOG+:"+Q(log);
   if(older)args+=" /XO";
   if(force)args+=" /IS /IT";
   if(preview)args+=" /L";
   if(args.Length>30000)throw new IOException("复制任务的文件清单过长，请分批复制后重新预览。");
   var start=new ProcessStartInfo(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows),"System32","robocopy.exe"),args);
   start.UseShellExecute=false;start.CreateNoWindow=true;
   using(var process=Process.Start(start)) {
    using(token.Register(()=>{try{if(!process.HasExited)process.Kill();}catch(InvalidOperationException){}})) {
     process.WaitForExit();token.ThrowIfCancellationRequested();return process.ExitCode;
    }
   }
  }
  internal static string NewLog(string run,string phase,int index) { Directory.CreateDirectory(LogDirectory);return Path.Combine(LogDirectory,run+".log"); }
  internal static void PruneLogs(string directory,int keep) { Directory.CreateDirectory(directory);foreach(var file in new DirectoryInfo(directory).GetFiles("*.log").OrderByDescending(f=>f.LastWriteTimeUtc).Skip(keep)){try{file.Delete();}catch(IOException){}catch(UnauthorizedAccessException){}} }
  internal static string Hash(string path,CancellationToken token) {
   token.ThrowIfCancellationRequested();using(var sha=SHA256.Create())using(var file=File.OpenRead(path))return Convert.ToBase64String(sha.ComputeHash(file));
  }
  internal static string Verify(CopyEntry entry,CancellationToken token) {
   var source=FileState.Read(entry.Source);var target=FileState.Read(entry.Target);
   if(!entry.BeforeSource.Same(source))return "源文件已变化";
   if(target==null)return "目标文件不存在";
   if(source.Length!=target.Length)return "目标文件大小不一致";
   try {return Hash(entry.Source,token)==Hash(entry.Target,token)?"成功":"内容校验不一致";}
   catch(IOException ex){return "校验失败："+ex.Message;}
  }
 }

 internal sealed class BusySpinner : Control {
  readonly System.Windows.Forms.Timer timer=new System.Windows.Forms.Timer();int frame;
  internal BusySpinner(){Width=64;Height=64;Visible=false;timer.Interval=75;timer.Tick+=(s,e)=>{frame=(frame+1)%12;Invalidate();};SetStyle(ControlStyles.UserPaint|ControlStyles.AllPaintingInWmPaint|ControlStyles.OptimizedDoubleBuffer,true);}
  internal void Start(){Visible=true;timer.Start();}
  internal void Stop(){timer.Stop();Visible=false;}
  protected override void OnPaint(PaintEventArgs e){base.OnPaint(e);e.Graphics.SmoothingMode=System.Drawing.Drawing2D.SmoothingMode.AntiAlias;float cx=Width/2f,cy=Height/2f;for(int i=0;i<12;i++){double a=(i*Math.PI/6)-Math.PI/2;int alpha=45+((i+12-frame)%12)*18;using(var brush=new SolidBrush(Color.FromArgb(Math.Min(255,alpha),Color.SteelBlue))){float x=cx+(float)Math.Cos(a)*22,y=cy+(float)Math.Sin(a)*22;e.Graphics.FillEllipse(brush,x-4,y-4,8,8);}}}
  protected override void Dispose(bool disposing){if(disposing)timer.Dispose();base.Dispose(disposing);}
 }
 internal sealed class MainForm : Form {
  [DllImport("user32.dll")]static extern IntPtr GetForegroundWindow();
  readonly TextBox destination=new TextBox(),status=new TextBox();
  readonly Button browse=new Button(),preview=new Button(),execute=new Button(),cancel=new Button(),logs=new Button();
  readonly CheckBox allNewer=new CheckBox(),ack=new CheckBox();
  readonly DataGridView grid=new DataGridView();
  readonly ProgressBar progress=new ProgressBar();
  readonly RichTextBox summary=new RichTextBox();readonly Label hint=new Label();readonly BusySpinner spinner=new BusySpinner();
  readonly Panel previewOverlay=new Panel();readonly Label previewStage=new Label();
  readonly System.Windows.Forms.Timer compareTimer=new System.Windows.Forms.Timer();
  readonly HashSet<CopyEntry> compared=new HashSet<CopyEntry>();
  CopyPlan plan;CancellationTokenSource work;bool busy,confirming,updatingChecks,refreshing;
  string runId;
  internal MainForm(string initialDestination) {
   Text="Kedit 安全批量复制";Width=1040;Height=700;MinimumSize=new Size(760,500);StartPosition=FormStartPosition.CenterScreen;
   Font=new Font("Microsoft YaHei UI",9F);
   var top=new TableLayoutPanel { Dock=DockStyle.Top,Height=104,ColumnCount=3,RowCount=3,Padding=new Padding(10) };
   top.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute,70));top.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));top.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute,110));
   top.Controls.Add(new Label { Text="目标目录",Dock=DockStyle.Fill,TextAlign=ContentAlignment.MiddleLeft },0,0);
   destination.Dock=DockStyle.Fill;destination.Text=initialDestination??"";top.Controls.Add(destination,1,0);
   browse.Text="选择目录";browse.Dock=DockStyle.Fill;top.Controls.Add(browse,2,0);
   hint.Text="先在资源管理器复制文件或文件夹（Ctrl+C），再选择目标目录并预览。";hint.Dock=DockStyle.Fill;hint.TextAlign=ContentAlignment.MiddleLeft;
   top.SetColumnSpan(hint,3);top.Controls.Add(hint,0,1);
   summary.Text="等待预览";summary.Dock=DockStyle.Fill;summary.Font=new Font(Font,FontStyle.Bold);summary.ReadOnly=true;summary.BorderStyle=BorderStyle.None;summary.BackColor=top.BackColor;summary.ScrollBars=RichTextBoxScrollBars.None;summary.Multiline=false;summary.TabStop=false;summary.DetectUrls=false;
   top.SetColumnSpan(summary,3);top.Controls.Add(summary,0,2);Controls.Add(top);
   var bottom=new FlowLayoutPanel { Dock=DockStyle.Bottom,Height=53,Padding=new Padding(8),FlowDirection=FlowDirection.RightToLeft };
   preview.Text="重新比对";preview.Width=90;execute.Text="开始复制";execute.Width=110;execute.Enabled=false;
   cancel.Text="取消任务";cancel.Width=90;cancel.Enabled=false;logs.Text="查看日志";logs.Width=90;
   allNewer.Text="选择全部较新文件（需确认）";allNewer.AutoSize=true;allNewer.Enabled=false;ack.Text="我确认覆盖勾选的较新文件";ack.AutoSize=true;ack.Visible=false;
   bottom.Controls.Add(execute);bottom.Controls.Add(cancel);bottom.Controls.Add(preview);bottom.Controls.Add(logs);bottom.Controls.Add(ack);bottom.Controls.Add(allNewer);Controls.Add(bottom);
   progress.Dock=DockStyle.Bottom;progress.Height=8;Controls.Add(progress);
   status.Dock=DockStyle.Bottom;status.Height=48;status.Multiline=true;status.ReadOnly=true;status.ScrollBars=ScrollBars.Vertical;status.Text="预览不会修改文件。";Controls.Add(status);
   grid.Dock=DockStyle.Fill;grid.AllowUserToAddRows=false;grid.AllowUserToDeleteRows=false;grid.ReadOnly=false;grid.RowHeadersVisible=false;grid.BackgroundColor=Color.White;
   grid.SelectionMode=DataGridViewSelectionMode.FullRowSelect;grid.AutoSizeColumnsMode=DataGridViewAutoSizeColumnsMode.Fill;
   var check=new DataGridViewCheckBoxColumn { Name="Cover",HeaderText="本次复制",FillWeight=12 };
   grid.Columns.Add(check);grid.Columns.Add("Action","处理方式");grid.Columns.Add("Path","文件（相对目标目录）");grid.Columns.Add("SourceTime","源修改时间");grid.Columns.Add("TargetTime","目标修改时间");
   grid.Columns["Action"].FillWeight=16;grid.Columns["Path"].FillWeight=55;grid.Columns["SourceTime"].FillWeight=20;grid.Columns["TargetTime"].FillWeight=20;
   foreach(DataGridViewColumn col in grid.Columns)if(col.Name!="Cover")col.ReadOnly=true;
   Controls.Add(grid);grid.BringToFront();
   previewOverlay.Size=new Size(320,125);previewOverlay.BackColor=Color.White;previewOverlay.Visible=false;
   spinner.Location=new Point((previewOverlay.Width-spinner.Width)/2,4);
   previewStage.Location=new Point(0,76);previewStage.Size=new Size(previewOverlay.Width,36);previewStage.TextAlign=ContentAlignment.MiddleCenter;previewStage.Font=new Font(Font.FontFamily,10F,FontStyle.Bold);previewStage.ForeColor=Color.FromArgb(45,65,85);
   previewOverlay.Controls.Add(spinner);previewOverlay.Controls.Add(previewStage);grid.Controls.Add(previewOverlay);grid.Resize+=(s,e)=>CenterPreviewOverlay();CenterPreviewOverlay();
   browse.Click+=(s,e)=>{using(var dialog=new FolderBrowserDialog()){dialog.SelectedPath=destination.Text;if(dialog.ShowDialog(this)==DialogResult.OK)destination.Text=dialog.SelectedPath;}};
   destination.TextChanged+=(s,e)=>{if(plan==null||busy)return;plan=null;compareTimer.Stop();compared.Clear();grid.Rows.Clear();allNewer.Enabled=false;ResetConfirmation();summary.Text="等待重新预览";status.Text="目标目录已改变，请重新预览后再复制。";};
   preview.Click+=async(s,e)=>await Preview();execute.Click+=async(s,e)=>await Execute();cancel.Click+=(s,e)=>{if(work!=null)work.Cancel();};
   logs.Click+=(s,e)=>{Directory.CreateDirectory(CopyEngine.LogDirectory);Process.Start("explorer.exe",CopyEngine.LogDirectory);};
   allNewer.CheckedChanged+=(s,e)=>{if(updatingChecks)return;updatingChecks=true;foreach(DataGridViewRow row in grid.Rows){var item=row.Tag as CopyEntry;if(item!=null&&item.Kind==CopyKind.Newer)row.Cells["Cover"].Value=allNewer.Checked;}updatingChecks=false;UpdateSelected();ResetConfirmation();};
   grid.CurrentCellDirtyStateChanged+=(s,e)=>{if(grid.IsCurrentCellDirty)grid.CommitEdit(DataGridViewDataErrorContexts.Commit);};
   grid.CellValueChanged+=(s,e)=>{if(e.RowIndex<0||e.ColumnIndex!=0||updatingChecks)return;UpdateSelected();ResetConfirmation();};
   grid.CellDoubleClick+=(s,e)=>{if(e.RowIndex<0)return;var item=grid.Rows[e.RowIndex].Tag as CopyEntry;if(item==null||item.Kind!=CopyKind.Newer)return;OpenCompare(item);};
   ack.CheckedChanged+=(s,e)=>{if(!busy&&confirming)execute.Enabled=ack.Checked;};
   compareTimer.Interval=900;compareTimer.Tick+=async(s,e)=>await RefreshComparedFiles();
   Activated+=async(s,e)=>await RefreshComparedFiles();
   Shown+=(s,e)=>{ActiveControl=preview;if(string.IsNullOrWhiteSpace(destination.Text)){status.Text="未能识别当前资源管理器目录。请选择目标目录，再预览。";return;}BeginInvoke(new Action(async()=>await Preview()));};
   FormClosing+=(s,e)=>{if(busy){e.Cancel=true;status.Text="复制正在运行。请先取消任务并等待结果。";}else compareTimer.Stop();};
  }
  void SetBusy(bool value) {busy=value;preview.Enabled=!value;browse.Enabled=!value;destination.Enabled=!value;grid.Enabled=!value;allNewer.Enabled=!value&&plan!=null&&plan.Count(CopyKind.Newer)>0;cancel.Enabled=value;execute.Enabled=!value&&plan!=null&&(plan.NewDirectories>0||plan.Entries.Any(x=>x.Kind!=CopyKind.Skip));}
  void ResetConfirmation(){confirming=false;ack.Checked=false;ack.Visible=false;int count=plan==null?0:plan.Count(CopyKind.New)+plan.Count(CopyKind.Replace)+plan.Entries.Count(x=>x.Kind==CopyKind.Newer&&x.Checked);execute.Text=count>0?"开始复制 "+count+" 个文件":"开始复制";if(!busy)execute.Enabled=plan!=null&&(plan.NewDirectories>0||count>0);}
  void UpdateSelected(){if(plan==null)return;int selected=0;foreach(DataGridViewRow row in grid.Rows){var item=row.Tag as CopyEntry;if(item!=null&&item.Kind==CopyKind.Newer){item.Checked=Convert.ToBoolean(row.Cells["Cover"].Value??false);row.Cells["Action"].Value=item.Checked?"覆盖较新目标":"保留目标（较新）";if(item.Checked)selected++;}}updatingChecks=true;allNewer.Checked=selected>0&&selected==plan.Count(CopyKind.Newer);updatingChecks=false;ShowSummary(Summary());}
  void ShowSummary(string value){summary.Text=value;foreach(Match match in Regex.Matches(value,@"\d+")){summary.Select(match.Index,match.Length);summary.SelectionColor=Color.Firebrick;}summary.Select(0,0);summary.SelectionColor=Color.Black;}
  void CenterPreviewOverlay(){int top=grid.ColumnHeadersHeight;previewOverlay.Location=new Point(Math.Max(0,(grid.ClientSize.Width-previewOverlay.Width)/2),Math.Max(top,top+(grid.ClientSize.Height-top-previewOverlay.Height)/2));}
  void ShowPreviewStage(string value){previewStage.Text=value;status.Text=value;ShowSummary("正在预览…");}
  async Task RefreshComparedFiles(){if(refreshing||busy||plan==null||compared.Count==0)return;refreshing=true;try{foreach(var entry in compared.ToArray()){
    try{var source=FileState.Read(entry.Source);var target=FileState.Read(entry.Target);
     if(source!=null&&entry.BeforeSource.Same(source)&&(entry.BeforeTarget==null?target==null:entry.BeforeTarget.Same(target)))continue;
     await Task.Run(()=>CopyEngine.RefreshCompared(entry));if(plan==null||!compared.Contains(entry))return;DisplayPlan();status.Text=entry.Kind==CopyKind.Skip?"WinMerge 修改已检测："+entry.Relative+" 的内容已相同，无需覆盖。":"WinMerge 修改已检测："+entry.Relative+" 已重新分类为 "+(entry.Kind==CopyKind.Newer?"目标较新":entry.Kind==CopyKind.New?"新增":"普通覆盖")+"。覆盖勾选已清除，请重新确认。";
    }catch(IOException){/* WinMerge may hold the file while saving; retry on the next tick. */}
    catch(UnauthorizedAccessException){/* Retry after WinMerge releases the file. */}
   }}catch(Exception ex){status.Text="自动刷新暂未完成："+ex.Message+"。可点击预览重新检查。";}finally{refreshing=false;}}
  string Summary(){if(plan==null)return "等待预览";int selected=plan.Entries.Count(x=>x.Kind==CopyKind.Newer&&x.Checked);return "本次将新增 "+plan.Count(CopyKind.New)+" 个、覆盖 "+(plan.Count(CopyKind.Replace)+selected)+" 个；保留较新 "+(plan.Count(CopyKind.Newer)-selected)+" 个；跳过相同文件 "+plan.Count(CopyKind.Skip)+" 个"+(plan.NewDirectories>0?"；新建目录 "+plan.NewDirectories+" 个":"")+"。";}
  static string Time(FileState state){return state==null?"":new DateTime(state.Ticks,DateTimeKind.Utc).ToLocalTime().ToString("yyyy-MM-dd HH:mm");}
  void DisplayPlan(){grid.Rows.Clear();foreach(var item in plan.Entries.Where(x=>x.Kind!=CopyKind.Skip)){bool selected=item.Kind!=CopyKind.Newer;int i=grid.Rows.Add(selected,item.Kind==CopyKind.New?"新增到目标":item.Kind==CopyKind.Replace?"覆盖目标文件":"保留目标（较新）",item.Relative,Time(item.BeforeSource),Time(item.BeforeTarget));var row=grid.Rows[i];row.Tag=item;if(selected){row.Cells["Cover"].ReadOnly=true;row.Cells["Cover"].Style.BackColor=Color.AliceBlue;}else row.DefaultCellStyle.BackColor=Color.LightYellow;}allNewer.Checked=false;allNewer.Enabled=plan.Count(CopyKind.Newer)>0;ShowSummary(Summary());hint.Text="已打勾的文件会复制；黄色的目标较新文件默认保留。双击黄色行可用 WinMerge 对比。";ResetConfirmation();if(plan.NewDirectories==0&&grid.Rows.Count==0){execute.Enabled=false;status.Text="无需复制。已核对相同元数据文件的内容。";}else status.Text="预览完成。请核对本次复制范围。较新文件勾选后需要再次确认。";}
  async Task Preview(){if(busy)return;CopyPlan next=null;try{compareTimer.Stop();compared.Clear();plan=null;grid.Rows.Clear();ResetConfirmation();if(!Directory.Exists(destination.Text)){status.Text="目标目录未识别或不存在。请选择目标目录，再点击预览。";ShowSummary("等待预览");return;}var paths=ReadClipboard();string target=destination.Text;work=new CancellationTokenSource();var token=work.Token;SetBusy(true);CenterPreviewOverlay();previewOverlay.Visible=true;previewOverlay.BringToFront();spinner.Start();ShowPreviewStage("正在整理文件清单…");runId=DateTime.Now.ToString("yyyyMMdd-HHmmss-fff")+"-"+Process.GetCurrentProcess().Id;next=await Task.Run(()=>{CopyEngine.PruneLogs(CopyEngine.LogDirectory,4);var p=CopyEngine.Plan(paths,target);Invoke(new Action(()=>{ShowPreviewStage("正在检查目标文件…");}));int n=0;foreach(var job in p.Jobs){token.ThrowIfCancellationRequested();int code=CopyEngine.Robo(job,true,true,CopyEngine.NewLog(runId,"preview",n++),token);if(code>=8)throw new IOException("预演遇到错误，请查看日志后重试。");}Invoke(new Action(()=>{ShowPreviewStage("正在完成预演…");}));return p;},token);plan=next;DisplayPlan();}catch(OperationCanceledException){status.Text="预览已取消。";ShowSummary("等待预览");}catch(Exception ex){status.Text=ex is InvalidOperationException?ex.Message+" 请先在资源管理器按 Ctrl+C 复制文件或文件夹。":"预览未完成："+ex.Message;ShowSummary("等待预览");plan=null;grid.Rows.Clear();}finally{spinner.Stop();previewOverlay.Visible=false;work=null;SetBusy(false);if(plan!=null)ResetConfirmation();}}
  async Task Execute(){if(busy||plan==null||refreshing){if(refreshing)status.Text="正在刷新 WinMerge 修改，请稍候。";return;}UpdateSelected();var selected=plan.Entries.Where(x=>x.Kind==CopyKind.Newer&&x.Checked).ToList();if(plan.Count(CopyKind.New)+plan.Count(CopyKind.Replace)+plan.NewDirectories+selected.Count==0){status.Text="未选择要覆盖的较新文件，本次无需复制。";return;}if(selected.Count>0&&!confirming){confirming=true;ack.Visible=true;ack.Checked=false;execute.Text="确认后执行";execute.Enabled=false;status.Text="即将用源文件覆盖勾选的 "+selected.Count+" 个较新目标。请勾选确认，再点击执行。";return;}if(selected.Count>0&&!ack.Checked)return;
   try{SetBusy(true);status.Text="正在复制。取消会停止后续任务；已完成的文件不会自动回滚。";work=new CancellationTokenSource();var token=work.Token;var report=await Task.Run(()=>Run(plan,selected,token));DisplayResults(report);}
   catch(Exception ex){status.Text="复制未完成："+ex.Message+"\r\n部分文件可能已复制，请重新预览核对。日志位于 "+CopyEngine.LogDirectory;}
   finally{work=null;SetBusy(false);ResetConfirmation();}
  }
  CopyReport Run(CopyPlan current,List<CopyEntry> selected,CancellationToken token){var report=new CopyReport();int total=current.Jobs.Count+selected.Count+current.Entries.Count(e=>e.ForceCopy);int done=0;var completedJobs=new HashSet<CopyJob>();var completedNewer=new HashSet<CopyEntry>();BeginInvoke(new Action(()=>{progress.Maximum=Math.Max(1,total);progress.Value=0;}));int n=0;
   try {
    CopyEngine.Recheck(current);CopyEngine.SyncExclusions(current);
    foreach(var job in current.Jobs){token.ThrowIfCancellationRequested();int code=CopyEngine.Robo(job,false,true,CopyEngine.NewLog(runId,"copy",n++),token);if(code>=8)throw new IOException("复制任务遇到错误，详情请查看日志。");completedJobs.Add(job);done++;int value=done;BeginInvoke(new Action(()=>{progress.Value=Math.Min(value,progress.Maximum);status.Text="已完成 "+value+" / "+total+" 个复制任务，正在继续……";}));}
    n=0;foreach(var entry in current.Entries.Where(e=>e.ForceCopy).Concat(selected)){token.ThrowIfCancellationRequested();if(!entry.BeforeSource.Same(FileState.Read(entry.Source))||!entry.BeforeTarget.Same(FileState.Read(entry.Target)))throw new IOException("待覆盖文件已变化，请重新预览："+entry.Relative);var job=new CopyJob { Source=Path.GetDirectoryName(entry.Source),Target=Path.GetDirectoryName(entry.Target) };job.Names.Add(Path.GetFileName(entry.Source));int code=CopyEngine.Robo(job,false,false,CopyEngine.NewLog(runId,"override",n++),token,entry.ForceCopy);if(code>=8)throw new IOException("覆盖文件遇到错误，详情请查看日志。");completedNewer.Add(entry);done++;int value=done;BeginInvoke(new Action(()=>{progress.Value=Math.Min(value,progress.Maximum);status.Text="已完成 "+value+" / "+total+" 个复制任务，正在继续……";}));}
   } catch(OperationCanceledException){report.Cancelled=true;}
   catch(Exception ex){report.Error=ex.Message;}
   foreach(var entry in current.Entries){
    if(entry.Kind==CopyKind.Skip)continue;
    if(entry.Kind==CopyKind.Newer&&!selected.Contains(entry)){report.Results.Add(Tuple.Create(entry,"保留目标"));continue;}
    bool completed=entry.Kind==CopyKind.Newer||entry.ForceCopy?completedNewer.Contains(entry):completedJobs.Any(job=>job.Folder?CopyEngine.Inside(entry.Source,job.Source):job.Source.Equals(Path.GetDirectoryName(entry.Source),StringComparison.OrdinalIgnoreCase)&&job.Names.Contains(Path.GetFileName(entry.Source),StringComparer.OrdinalIgnoreCase));
    string result;
    try{result=CopyEngine.Verify(entry,CancellationToken.None);}catch(Exception ex){result="核验失败："+ex.Message;}
    if(!completed)result=result=="成功"?"内容一致，任务中断":"未完成："+result;
    report.Results.Add(Tuple.Create(entry,result));
   }
   return report;
  }
  void DisplayResults(CopyReport report){compareTimer.Stop();compared.Clear();var results=report.Results;int added=results.Count(x=>x.Item1.Kind==CopyKind.New&&x.Item2=="成功"),replaced=results.Count(x=>x.Item1.Kind==CopyKind.Replace&&x.Item2=="成功"),newer=results.Count(x=>x.Item1.Kind==CopyKind.Newer&&x.Item2=="成功"),kept=results.Count(x=>x.Item2=="保留目标"),failed=results.Count-added-replaced-newer-kept;grid.Rows.Clear();foreach(var pair in results){var item=pair.Item1;string label=pair.Item2=="成功"?(item.Kind==CopyKind.New?"新增成功":item.Kind==CopyKind.Replace?"覆盖成功":"较新文件覆盖成功"):pair.Item2;int i=grid.Rows.Add(pair.Item2=="成功",label,item.Relative,Time(item.BeforeSource),Time(FileState.Read(item.Target)));grid.Rows[i].Cells["Cover"].ReadOnly=true;grid.Rows[i].Tag=null;if(pair.Item2!="成功")grid.Rows[i].DefaultCellStyle.BackColor=pair.Item2=="保留目标"?Color.LightYellow:Color.MistyRose;}allNewer.Enabled=false;execute.Enabled=false;plan=null;ShowSummary("新增成功 "+added+"　覆盖成功 "+replaced+"　较新文件覆盖成功 "+newer+"　保留 "+kept+"　需检查 "+failed);status.Text=report.Cancelled?"任务已取消。列表显示已核验结果；请重新预览确认余下文件。":report.Error!=null?"任务未完成："+report.Error+"\r\n列表显示已核验结果；请查看日志并重新预览。":failed==0?"复制完成。已逐一核对复制文件的内容。":"有 "+failed+" 个文件未通过核对，请查看列表并重新预览。";}
  static string[] ReadClipboard(){var data=Clipboard.GetDataObject();if(data==null||!data.GetDataPresent(DataFormats.FileDrop))throw new InvalidOperationException("剪贴板中没有文件。请先在资源管理器中按 Ctrl+C。");if(data.GetDataPresent("Preferred DropEffect")){var stream=data.GetData("Preferred DropEffect") as MemoryStream;if(stream!=null){var bytes=stream.ToArray();if(bytes.Length>=4&&(BitConverter.ToInt32(bytes,0)&2)!=0)throw new InvalidOperationException("检测到剪切操作，请重新按 Ctrl+C 复制。 ");}}var paths=data.GetData(DataFormats.FileDrop) as string[];if(paths==null||paths.Length==0)throw new InvalidOperationException("剪贴板中没有文件。 ");return paths;}
  void OpenCompare(CopyEntry entry){try{string exe=FindWinMerge();if(exe==null)throw new InvalidOperationException("未找到 WinMerge。请先安装或注册 WinMerge。");if(!File.Exists(entry.Source)||!File.Exists(entry.Target))throw new IOException("文件已变化，请重新预览。");var info=new ProcessStartInfo(exe,"/e /u \""+entry.Source+"\" \""+entry.Target+"\"");Process.Start(info);compared.Add(entry);compareTimer.Start();status.Text="WinMerge 已打开。保存修改后，这一行会自动重新检查。";}catch(Exception ex){MessageBox.Show(ex.Message,"WinMerge 对比无法打开",MessageBoxButtons.OK,MessageBoxIcon.Error);}}
  static string FindWinMerge(){foreach(var hive in new[]{Registry.CurrentUser,Registry.LocalMachine})foreach(var name in new[]{"WinMergeU.exe","WinMerge.exe"})using(var key=hive.OpenSubKey(@"SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\"+name)){var path=key==null?null:key.GetValue("") as string;if(path!=null&&File.Exists(path))return path;}foreach(string root in new[]{Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles),Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86)})foreach(string name in new[]{"WinMergeU.exe","WinMerge.exe"}){string path=Path.Combine(root,"WinMerge",name);if(File.Exists(path))return path;}return null;}
 }
 internal static class Program {
  [DllImport("user32.dll")]static extern IntPtr GetForegroundWindow();
  internal static string ExplorerFolder(long hwnd){try{dynamic shell=Activator.CreateInstance(Type.GetTypeFromProgID("Shell.Application"));foreach(dynamic window in shell.Windows())if((long)window.HWND==hwnd){string path=window.Document.Folder.Self.Path;return Directory.Exists(path)?path:null;}}catch{}return null;}
  internal static bool TryHandle(string value,out long hwnd){hwnd=0;if(value.StartsWith("0x",StringComparison.OrdinalIgnoreCase))return long.TryParse(value.Substring(2),NumberStyles.AllowHexSpecifier,CultureInfo.InvariantCulture,out hwnd);return long.TryParse(value,NumberStyles.Integer,CultureInfo.InvariantCulture,out hwnd);}
  internal static string Destination(string[] args){if(args.Length==2&&args[0]=="--explorer-hwnd"){long hwnd;return TryHandle(args[1],out hwnd)?ExplorerFolder(hwnd):null;}if(args.Length>0)return args[0];return ExplorerFolder(GetForegroundWindow().ToInt64());}
  [STAThread]static void Main(string[] args){Application.EnableVisualStyles();Application.SetCompatibleTextRenderingDefault(false);string destination=Destination(args);
   Application.Run(new MainForm(destination));}
 }
}
