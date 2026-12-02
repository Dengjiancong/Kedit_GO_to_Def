using System;
using System.Collections.Generic;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Documents;
using System.Windows.Input;
using System.Windows.Media;

namespace Kedit.Console {
 internal sealed class ColumnFillWindow : Window {
  readonly string folder, source, sizeSettings;
  string draftPath, preferencePath;
  bool allowClose, composing, waiting, sent, initialImeAdjusted;
  System.Windows.Threading.DispatcherTimer exchange, draftTimer;
  Button completed;
  bool Live { get { return File.Exists(Path.Combine(folder,"live")); } }

  [System.Runtime.InteropServices.DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
  [System.Runtime.InteropServices.DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr hwnd,IntPtr after,int x,int y,int width,int height,uint flags);
  [System.Runtime.InteropServices.DllImport("imm32.dll")] static extern IntPtr ImmGetContext(IntPtr hwnd);
  [System.Runtime.InteropServices.DllImport("imm32.dll")] static extern bool ImmSetOpenStatus(IntPtr context,bool open);
  [System.Runtime.InteropServices.DllImport("imm32.dll")] static extern bool ImmReleaseContext(IntPtr hwnd,IntPtr context);
  readonly TextBox editor = new TextBox();
  readonly TextBlock status = new TextBlock();
  readonly CheckBox skip = new CheckBox { Content="列编辑跳过空白行", Foreground=Brushes.WhiteSmoke };
  readonly Stack<State> undo = new Stack<State>(), redo = new Stack<State>();
  SelectionOverlay overlay;
  bool rectangle, dragging, changing;
  int ar, br, ac, bc;
  string previous, cachedText;
  string[] cachedLines;
  int[] cachedStarts;
  const int TabSize=4;
  sealed class State {
   internal string Text; internal int Start, Length, A, B, C, D; internal bool Rectangle;
  }
  internal ColumnFillWindow(string directory,string settingsPath=null) {
   folder=directory; source=File.ReadAllText(Path.Combine(folder,"source.txt"));
   Title="Kedit 列编辑"; Width=1000; Height=700; MinWidth=700; MinHeight=450;
   sizeSettings=settingsPath??Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"Kedit","ColumnEditor","window-size.txt");
   preferencePath=sizeSettings+".exit-without-prompt";
   using(var sha=System.Security.Cryptography.SHA256.Create()) {
    string key=BitConverter.ToString(sha.ComputeHash(Encoding.UTF8.GetBytes(source))).Replace("-","");
    draftPath=Path.Combine(Path.GetDirectoryName(sizeSettings),"drafts",key+".txt");
   }
   Closing+=delegate(object sender,System.ComponentModel.CancelEventArgs e) {
    if(allowClose || !Live)return;
    if(waiting){e.Cancel=true;status.Text="正在写回，请等待响应。";return;}
    if(!ConfirmExit()){e.Cancel=true;return;}
    if(!PersistDraft()){e.Cancel=true;return;}
   };
   var screen=System.Windows.Forms.Screen.FromHandle(GetForegroundWindow());
   WindowStartupLocation=WindowStartupLocation.Manual;
   SourceInitialized+=delegate {
    var hwnd=new System.Windows.Interop.WindowInteropHelper(this).Handle;
    var area=screen.WorkingArea;
    // Position on the invoking monitor before converting its pixels to WPF units.
    SetWindowPos(hwnd,IntPtr.Zero,area.Left,area.Top,0,0,0x15);
    var transform=PresentationSource.FromVisual(this).CompositionTarget.TransformFromDevice;
    Vector available=transform.Transform(new Vector(area.Width,area.Height));
    double requestedWidth=available.X*.85,requestedHeight=Math.Min(700,available.Y*.85);
    try {
     var parts=File.ReadAllText(sizeSettings).Split('|');double w,h;
     if(parts.Length==2 && double.TryParse(parts[0],System.Globalization.NumberStyles.Float,System.Globalization.CultureInfo.InvariantCulture,out w)
      && double.TryParse(parts[1],System.Globalization.NumberStyles.Float,System.Globalization.CultureInfo.InvariantCulture,out h)
      && !double.IsNaN(w)&&!double.IsInfinity(w)&&!double.IsNaN(h)&&!double.IsInfinity(h)&&w>0&&h>0){requestedWidth=w;requestedHeight=h;}
    }catch(IOException){}catch(UnauthorizedAccessException){}
    MinWidth=Math.Min(700,available.X);MinHeight=Math.Min(450,available.Y);
    Width=Math.Max(MinWidth,Math.Min(requestedWidth,available.X));
    Height=Math.Max(MinHeight,Math.Min(requestedHeight,available.Y));
    var pixels=PresentationSource.FromVisual(this).CompositionTarget.TransformToDevice.Transform(new Vector(Width,Height));
    SetWindowPos(hwnd,IntPtr.Zero,area.Left+(area.Width-(int)pixels.X)/2,area.Top+(area.Height-(int)pixels.Y)/2,(int)pixels.X,(int)pixels.Y,0x14);
   };
   Closed+=delegate {
    try {
     var bounds=WindowState==WindowState.Normal?new Rect(Left,Top,ActualWidth,ActualHeight):RestoreBounds;
     if(bounds.Width<=0||bounds.Height<=0)return;
     Directory.CreateDirectory(Path.GetDirectoryName(sizeSettings));
     File.WriteAllText(sizeSettings,bounds.Width.ToString(System.Globalization.CultureInfo.InvariantCulture)+"|"+bounds.Height.ToString(System.Globalization.CultureInfo.InvariantCulture));
    }catch(IOException){}catch(UnauthorizedAccessException){}
   };
   Background=new SolidColorBrush(Color.FromRgb(25,29,38)); Foreground=Brushes.WhiteSmoke;
   var root=new DockPanel { Margin=new Thickness(18) }; Content=root;
   var header=new StackPanel { Margin=new Thickness(0,0,0,12) };
   DockPanel.SetDock(header,Dock.Top); root.Children.Add(header);
   header.Children.Add(new TextBlock { Text="直接编辑文本 · Alt + 鼠标拖动选择矩形 · 方向键移动，Shift+方向键扩展", Margin=new Thickness(0,0,0,8) });
   header.Children.Add(skip);
   var exitPrompt=new CheckBox {Content="退出时询问",Foreground=Foreground,IsChecked=!File.Exists(preferencePath)};
   header.Children.Add(exitPrompt);
   exitPrompt.Click+=delegate {try {Directory.CreateDirectory(Path.GetDirectoryName(preferencePath));if(exitPrompt.IsChecked==true)File.Delete(preferencePath);else File.WriteAllText(preferencePath,"1");}catch(Exception ex){status.Text=ex.Message;}};
   var footer=new DockPanel { Margin=new Thickness(0,12,0,0) };
   DockPanel.SetDock(footer,Dock.Bottom); root.Children.Add(footer);
   var buttons=new StackPanel { Orientation=Orientation.Horizontal };
   DockPanel.SetDock(buttons,Dock.Right); footer.Children.Add(buttons);
   var confirm=new Button { Content="确认写回  Ctrl+Enter", Padding=new Thickness(16,8,16,8) };
   var cancel=new Button { Content="取消", Padding=new Thickness(16,8,16,8), Margin=new Thickness(10,0,0,0), IsCancel=false };
   buttons.Children.Add(confirm); buttons.Children.Add(cancel); footer.Children.Add(status);
   completed=new Button {Content="确认已写回并关闭",Padding=new Thickness(12,8,12,8),Visibility=Visibility.Collapsed};
   buttons.Children.Add(completed);
   completed.Click+=delegate { try { if(File.Exists(draftPath))File.Delete(draftPath);allowClose=true;Close(); }catch(Exception ex){status.Text=ex.Message;} };
   var copy=new Button {Content="复制全部",Padding=new Thickness(12,8,12,8)};buttons.Children.Add(copy);
   copy.Click+=delegate {try{Clipboard.SetText(editor.Text);}catch(Exception ex){status.Text=ex.Message;}};
   confirm.Click+=delegate { Save(); }; cancel.Click+=delegate { Close(); };
   editor.AcceptsReturn=true; editor.AcceptsTab=true; editor.TextWrapping=TextWrapping.NoWrap;
   editor.VerticalScrollBarVisibility=ScrollBarVisibility.Auto; editor.HorizontalScrollBarVisibility=ScrollBarVisibility.Auto;
   editor.Background=new SolidColorBrush(Color.FromRgb(16,21,29)); editor.Foreground=Brushes.WhiteSmoke;
   editor.CaretBrush=Brushes.White; editor.SelectionBrush=Brushes.SteelBlue;
   editor.FontFamily=new FontFamily("Consolas"); editor.FontSize=15; editor.Padding=new Thickness(10);
   editor.IsUndoEnabled=false; editor.Text=source; previous=source;
   var decorator=new AdornerDecorator { Child=editor }; root.Children.Add(decorator);
   InputMethod.SetPreferredImeState(editor,InputMethodState.Off);
   InputMethod.SetPreferredImeConversionMode(editor,ImeConversionModeValues.Alphanumeric);
   editor.GotKeyboardFocus+=delegate {
    if(initialImeAdjusted)return;
    Dispatcher.BeginInvoke(System.Windows.Threading.DispatcherPriority.Input,new Action(delegate {
     if(initialImeAdjusted || !editor.IsKeyboardFocusWithin)return;
     initialImeAdjusted=true;
     InputMethod.Current.ImeState=InputMethodState.Off;
     var sourceWindow=PresentationSource.FromVisual(editor) as System.Windows.Interop.HwndSource;
     if(sourceWindow==null)return;
     IntPtr hwnd=sourceWindow.Handle, context=ImmGetContext(hwnd);
     if(context==IntPtr.Zero)return;
     try {ImmSetOpenStatus(context,false);} finally {ImmReleaseContext(hwnd,context);}
    }));
   };
   TextCompositionManager.AddPreviewTextInputStartHandler(editor,delegate {composing=true;});
   TextCompositionManager.AddPreviewTextInputHandler(editor,delegate {composing=false;});
   Loaded+=delegate {
    overlay=new SelectionOverlay(editor,this);
    AdornerLayer.GetAdornerLayer(editor).Add(overlay); editor.Focus(); Refresh();
   };
   if(Live) {
    Loaded+=delegate {
     if(File.Exists(draftPath) && MessageBox.Show(this,"发现该选区的恢复草稿，是否恢复？","恢复编辑",MessageBoxButton.YesNo)==MessageBoxResult.Yes)editor.Text=File.ReadAllText(draftPath);
    };
    draftTimer=new System.Windows.Threading.DispatcherTimer {Interval=TimeSpan.FromSeconds(2)};
    draftTimer.Tick+=delegate {if(editor.Text!=source)PersistDraft();};draftTimer.Start();
    exchange=new System.Windows.Threading.DispatcherTimer {Interval=TimeSpan.FromMilliseconds(150)};
    exchange.Tick+=delegate {
     string reply=Path.Combine(folder,"reply.txt");if(!waiting||!File.Exists(reply))return;
     string text;try{text=File.ReadAllText(reply);if(text.Length==0)return;File.Delete(reply);}catch(IOException){return;}
     waiting=false;editor.IsReadOnly=false;sent=text=="SENT";
     completed.Visibility=sent?Visibility.Visible:Visibility.Collapsed;
     status.Text=sent?"已发送，请检查 Kedit 内容；确认正确后再关闭。":text;
     if(!sent){Activate();editor.Focus();}
    };exchange.Start();
    Closed+=delegate {exchange.Stop();draftTimer.Stop();};
   }
   editor.TextChanged+=delegate {
    if(!changing) {
     var state=Capture(); state.Text=previous; state.Start=Math.Min(state.Start,previous.Length); state.Length=0;
     undo.Push(state); redo.Clear(); rectangle=false;
    }
    sent=false;if(completed!=null)completed.Visibility=Visibility.Collapsed;
    previous=editor.Text; Refresh();
   };
   editor.SelectionChanged+=delegate { Refresh(); };
   editor.AddHandler(ScrollViewer.ScrollChangedEvent,new ScrollChangedEventHandler(delegate { Refresh(); }));
   editor.PreviewMouseLeftButtonDown+=delegate(object sender,MouseButtonEventArgs e) {
    // Scrollbar interaction belongs to the viewport, not the text selection.
    DependencyObject target=e.OriginalSource as DependencyObject;
    while(target!=null && target!=editor) {
     if(target is System.Windows.Controls.Primitives.ScrollBar)return;
     target=target is Visual?VisualTreeHelper.GetParent(target):null;
    }
    if((Keyboard.Modifiers&ModifierKeys.Alt)==0) {
     rectangle=false;
     if(e.ClickCount==2 && Keyboard.Modifiers==ModifierKeys.None) {
      int index=editor.GetCharacterIndexFromPoint(e.GetPosition(editor),false);
      int start,length;
      if(IdentifierRange(editor.Text,index,out start,out length)){editor.Focus();editor.Select(start,length);e.Handled=true;}
     }
     Refresh(); return;
    }
    BeginRectangle(e.GetPosition(editor));
    dragging=true; editor.CaptureMouse(); Refresh(); e.Handled=true;
   };
   editor.PreviewMouseMove+=delegate(object sender,MouseEventArgs e) {
    if(!dragging)return;
    Point p=e.GetPosition(editor);
    Rect bounds=TextViewport();
    if(p.Y<bounds.Top)editor.ScrollToVerticalOffset(Math.Max(0,editor.VerticalOffset-22));
    if(p.Y>bounds.Bottom)editor.ScrollToVerticalOffset(editor.VerticalOffset+22);
    if(p.X<bounds.Left)editor.ScrollToHorizontalOffset(Math.Max(0,editor.HorizontalOffset-20));
    if(p.X>bounds.Right)editor.ScrollToHorizontalOffset(editor.HorizontalOffset+20);
    editor.UpdateLayout();
    Hit(p,out br,out bc); Refresh(); e.Handled=true;
   };
   editor.PreviewMouseLeftButtonUp+=delegate(object sender,MouseButtonEventArgs e) {
    if(!dragging)return; dragging=false; editor.ReleaseMouseCapture(); e.Handled=true;
   };
   editor.LostMouseCapture+=delegate { dragging=false; };
   editor.PreviewTextInput+=delegate(object sender,TextCompositionEventArgs e) {
    if(rectangle && !string.IsNullOrEmpty(e.Text)) { ApplyRectangle(e.Text,0); e.Handled=true; }
   };
   DataObject.AddPastingHandler(editor,delegate(object sender,DataObjectPastingEventArgs e) {
    if(!rectangle)return;
    if(e.DataObject.GetDataPresent(DataFormats.UnicodeText)) {
     string text=e.DataObject.GetData(DataFormats.UnicodeText) as string;
     if(text!=null && text.IndexOfAny(new[]{'\r','\n'})<0)ApplyRectangle(text,0);
     else status.Text="列选区仅支持单行粘贴；点击文本后可正常粘贴多行。";
    }
    e.CancelCommand();
   });
   editor.CommandBindings.Add(new CommandBinding(ApplicationCommands.Undo,delegate { Restore(undo,redo); },delegate(object s,CanExecuteRoutedEventArgs e){e.CanExecute=undo.Count>0;e.Handled=true;}));
   editor.CommandBindings.Add(new CommandBinding(ApplicationCommands.Redo,delegate { Restore(redo,undo); },delegate(object s,CanExecuteRoutedEventArgs e){e.CanExecute=redo.Count>0;e.Handled=true;}));
   PreviewKeyDown+=OnKey;
   Refresh();
  }
  Rect TextViewport() {
   var host=editor.Template.FindName("PART_ContentHost",editor) as FrameworkElement;
   if(host==null)return new Rect(0,0,editor.ActualWidth,editor.ActualHeight);
   var scroll=host as ScrollViewer;
   Point origin=host.TranslatePoint(new Point(0,0),editor);
   return new Rect(origin.X,origin.Y,scroll==null?host.ActualWidth:scroll.ViewportWidth,scroll==null?host.ActualHeight:scroll.ViewportHeight);
  }
  // TextBox caret visibility requests must not override the rectangle's viewport.
  void PreserveView(Action edit) {
   double x=editor.HorizontalOffset,y=editor.VerticalOffset;
   RequestBringIntoViewEventHandler suppress=delegate(object sender,RequestBringIntoViewEventArgs e){e.Handled=true;};
   editor.AddHandler(FrameworkElement.RequestBringIntoViewEvent,suppress,true);
   try { edit();editor.UpdateLayout();editor.ScrollToHorizontalOffset(x);editor.ScrollToVerticalOffset(y);editor.UpdateLayout(); }
   finally { editor.RemoveHandler(FrameworkElement.RequestBringIntoViewEvent,suppress); }
  }
  internal void BeginRectangle(Point point) {
   Hit(point,out ar,out ac);br=ar;bc=ac;rectangle=true;
   PreserveView(delegate { editor.Focus();editor.Select(IndexAt(ar,ac),0); });
   Refresh();
  }
  internal static bool IdentifierRange(string text,int index,out int start,out int length) {
   start=index;length=0;
   if(index<0||index>=text.Length||!IdentifierChar(text[index]))return false;
   int end=index+1;
   while(start>0&&IdentifierChar(text[start-1]))start--;
   while(end<text.Length&&IdentifierChar(text[end]))end++;
   length=end-start;return true;
  }
  static bool IdentifierChar(char c) { return c=='_'||c>='a'&&c<='z'||c>='A'&&c<='Z'||c>='0'&&c<='9'; }
  internal void MoveRectangle(int dx,int dy) {
   if(!rectangle)return;
   dx=Math.Max(-Math.Min(ac,bc),dx);
   dy=Math.Max(-Math.Min(ar,br),Math.Min(Lines().Length-1-Math.Max(ar,br),dy));
   ac+=dx;bc+=dx;ar+=dy;br+=dy;
   PreserveView(delegate { editor.Select(IndexAt(br,bc),0); });
   FollowRectangle(dx,dy);
   Refresh();
  }
  internal void ExtendRectangle(int dx,int dy) {
   if(!rectangle)return;
   bc=Math.Max(0,bc+dx);
   br=Math.Max(0,Math.Min(Lines().Length-1,br+dy));
   PreserveView(delegate { editor.Select(IndexAt(br,bc),0); });
   // Follow the moving endpoint even when it crosses the fixed anchor.
   FollowRectangle(0,0);
   Refresh();
  }
  void FollowRectangle(int dx,int dy) {
   editor.UpdateLayout();
   int row=dy<0?Math.Min(ar,br):dy>0?Math.Max(ar,br):br;
   Rect bounds=TextViewport();
   Rect caret=editor.GetRectFromCharacterIndex(IndexAt(row,bc));
   if(caret.IsEmpty || caret.Top<bounds.Top || caret.Bottom>bounds.Bottom) {
    editor.ScrollToLine(row);editor.UpdateLayout();
   }
   bounds=TextViewport();
   int column=dx<0?Math.Min(ac,bc):dx>0?Math.Max(ac,bc):bc;
   double x=XAt(row,column),padding=Math.Min(12,bounds.Width/4);
   if(x<bounds.Left+padding)
    editor.ScrollToHorizontalOffset(Math.Max(0,editor.HorizontalOffset+x-bounds.Left-padding));
   else if(x>bounds.Right-padding)
    editor.ScrollToHorizontalOffset(editor.HorizontalOffset+x-bounds.Right+padding);
   editor.UpdateLayout();
  }
  internal void ExitRectangle() {
   dragging=false;
   if(editor.IsMouseCaptured)editor.ReleaseMouseCapture();
   PreserveView(delegate { editor.Select(IndexAt(br,bc),0); });
   rectangle=false;Refresh();
  }
  void OnKey(object sender,KeyEventArgs e) {
   Key key=e.Key==Key.ImeProcessed?e.ImeProcessedKey:(e.Key==Key.System?e.SystemKey:e.Key);
   if(key==Key.Escape && (composing || e.Key==Key.ImeProcessed)) {composing=false;return;}
   if(key==Key.Escape && rectangle) {
    ExitRectangle();e.Handled=true;return;
   }
   if(key==Key.Escape){e.Handled=true;if(!e.IsRepeat)Close();return;}
   bool ctrl=(Keyboard.Modifiers&ModifierKeys.Control)!=0;
   if(ctrl&&key==Key.Enter) { Save(); e.Handled=true; return; }
   if(!editor.IsKeyboardFocusWithin)return;
   if(ctrl&&(key==Key.Z||key==Key.Y)) { if(key==Key.Y||(Keyboard.Modifiers&ModifierKeys.Shift)!=0)Restore(redo,undo);else Restore(undo,redo); e.Handled=true; return; }
   if(!rectangle)return;
   if((Keyboard.Modifiers==ModifierKeys.None || Keyboard.Modifiers==ModifierKeys.Shift) && (key==Key.Left||key==Key.Right||key==Key.Up||key==Key.Down)) {
    int dx=key==Key.Left?-1:key==Key.Right?1:0,dy=key==Key.Up?-1:key==Key.Down?1:0;
    if(Keyboard.Modifiers==ModifierKeys.Shift)ExtendRectangle(dx,dy);else MoveRectangle(dx,dy);
    e.Handled=true;return;
   }
   if(ctrl&&(key==Key.C||key==Key.X)) {
    if(ac==bc){e.Handled=true;return;}
    try { Clipboard.SetText(CopyRectangle(editor.Text,Math.Min(ar,br),Math.Max(ar,br),Math.Min(ac,bc),Math.Max(ac,bc))); if(key==Key.X)ApplyRectangle("",0); }
    catch(Exception ex) { status.Text="剪贴板暂不可用："+ex.Message; }
    e.Handled=true;return;
   }
   if(ctrl&&key==Key.A) { rectangle=false;Refresh();return; }
   if(key==Key.Back||key==Key.Delete) { ApplyRectangle("",key==Key.Back?-1:1); e.Handled=true; }
   else if(key==Key.Tab) { ApplyRectangle(new string(' ',TabSize-Math.Min(ac,bc)%TabSize),0); e.Handled=true; }
   else if(key==Key.Enter) {
    // Enter is an ordinary newline at the active end, never confirmation.
    int index=IndexAt(br,bc); rectangle=false; editor.Select(index,0); Refresh();
   }
   else if(key==Key.Left||key==Key.Right||key==Key.Up||key==Key.Down||key==Key.Home||key==Key.End) {
    int index=IndexAt(br,bc); rectangle=false; editor.Select(index,0); Refresh();
   }
  }
  State Capture() { return new State { Text=editor.Text,Start=editor.SelectionStart,Length=editor.SelectionLength,Rectangle=rectangle,A=ar,B=br,C=ac,D=bc }; }
  void Restore(Stack<State> from,Stack<State> to) {
   if(from.Count==0)return; to.Push(Capture()); State s=from.Pop(); changing=true;
   try { PreserveView(delegate { editor.Text=s.Text; editor.Select(Math.Min(s.Start,s.Text.Length),Math.Min(s.Length,s.Text.Length-Math.Min(s.Start,s.Text.Length)));
    rectangle=s.Rectangle;ar=s.A;br=s.B;ac=s.C;bc=s.D;previous=s.Text; });
   } finally { changing=false; } Refresh();
  }
  internal void ApplyRectangle(string text,int deletion) {
   int left=Math.Min(ac,bc),right=Math.Max(ac,bc),count;
   if(left==right && deletion<0) { if(left==0)return; left--; }
   else if(left==right && deletion>0)right++;
   string result=Transform(editor.Text,text,Math.Min(ar,br),Math.Max(ar,br),left,right,TabSize,skip.IsChecked==true,out count);
   if(result==editor.Text) {
    // Replacing a selection with identical text still collapses it for subsequent typing.
    if(left!=right && text.Length>0){ac=bc=VisualColumn(text,left);Refresh();}
    return;
   }
   undo.Push(Capture());redo.Clear();changing=true;
   try { PreserveView(delegate { editor.Text=result;previous=result;ac=bc=VisualColumn(text,left);editor.Select(IndexAt(br,bc),0); }); } finally { changing=false; }
   Refresh();
  }
  static int VisualColumn(string text,int column) { foreach(char c in text)column+=c=='\t'?TabSize-column%TabSize:1; return column; }
  string[] Lines() {
   if(cachedText!=editor.Text) {
    cachedText=editor.Text;cachedLines=Regex.Split(cachedText,"\r\n|\n|\r");
    cachedStarts=new int[cachedLines.Length];var matches=Regex.Matches(cachedText,"\r\n|\n|\r");
    for(int i=0;i<matches.Count;i++)cachedStarts[i+1]=matches[i].Index+matches[i].Length;
   }return cachedLines;
  }
  int StartOf(int row) { Lines(); return cachedStarts[Math.Max(0,Math.Min(row,cachedStarts.Length-1))]; }
  int IndexAt(int row,int col) {
   string[] lines=Lines();row=Math.Max(0,Math.Min(row,lines.Length-1));int width=0,i=0;
   while(i<lines[row].Length&&width<col){width=VisualColumn(lines[row][i].ToString(),width);i++;}
   return StartOf(row)+i;
  }
  double CellWidth { get { return new FormattedText("M",System.Globalization.CultureInfo.InvariantCulture,FlowDirection.LeftToRight,new Typeface(editor.FontFamily,FontStyles.Normal,FontWeights.Normal,FontStretches.Normal),editor.FontSize,Brushes.White,VisualTreeHelper.GetDpi(editor).PixelsPerDip).WidthIncludingTrailingWhitespace; } }
  // Use actual TextBox character rectangles, including its rendered tab widths.
  double XAt(int row,int column) {
   string line=Lines()[row];int start=StartOf(row),width=0;
   for(int i=0;i<line.Length;i++) {
    int next=VisualColumn(line[i].ToString(),width);
    if(column<=next) {
     Rect a=editor.GetRectFromCharacterIndex(start+i),b=editor.GetRectFromCharacterIndex(start+i+1);
     if(a.IsEmpty||b.IsEmpty)return 10-editor.HorizontalOffset+column*CellWidth;
     return a.X+(b.X-a.X)*(column-width)/(next-width);
    } width=next;
   }
   Rect end=editor.GetRectFromCharacterIndex(start+line.Length);
   return (end.IsEmpty?10-editor.HorizontalOffset:end.X)+(column-width)*CellWidth;
  }
  void Hit(Point point,out int row,out int col) {
   int index=editor.GetCharacterIndexFromPoint(point,true);if(index<0)index=editor.Text.Length;
   row=Regex.Matches(editor.Text.Substring(0,Math.Min(index,editor.Text.Length)),"\r\n|\n|\r").Count;
   string line=Lines()[row]; int max=VisualColumn(line,0)+Math.Max(10,(int)(editor.ActualWidth/CellWidth));
   int lo=0,hi=max;while(lo<hi){int mid=(lo+hi)/2;if(point.X>(XAt(row,mid)+XAt(row,mid+1))/2)lo=mid+1;else hi=mid;}col=lo;
  }
  void Refresh() {
   if(overlay!=null)overlay.InvalidateVisual();
   status.Text=rectangle?"列选区："+(Math.Min(ar,br)+1)+"～"+(Math.Max(ar,br)+1)+" 行 · "+(Math.Abs(ac-bc)==0?"同时插入":"替换 "+Math.Abs(ac-bc)+" 列"):"普通编辑 · Enter 换行 · Ctrl+Z 撤销";
  }
  bool PersistDraft() {
   try {Directory.CreateDirectory(Path.GetDirectoryName(draftPath));string tmp=draftPath+".tmp";File.WriteAllText(tmp,editor.Text,new UTF8Encoding(false));if(File.Exists(draftPath))File.Replace(tmp,draftPath,null);else File.Move(tmp,draftPath);return true;}
   catch(Exception ex){status.Text="草稿保存失败："+ex.Message;return false;}
  }
  bool ConfirmExit() {
   if(File.Exists(preferencePath))return true;
   var dialog=new Window {Title="退出列编辑",Owner=this,Width=440,Height=210,ResizeMode=ResizeMode.NoResize,WindowStartupLocation=WindowStartupLocation.CenterOwner,Background=Background,Foreground=Foreground};
   var panel=new StackPanel {Margin=new Thickness(18)};dialog.Content=panel;
   panel.Children.Add(new TextBlock {Text="是否退出？编辑内容会保留为恢复草稿。\n空格确认退出，Esc 返回编辑。",Margin=new Thickness(0,0,0,16)});
   var remember=new CheckBox {Content="不再提示（以后直接退出并保留草稿）",Foreground=Foreground};panel.Children.Add(remember);
   var yes=new Button {Content="退出",Margin=new Thickness(0,16,0,0)};panel.Children.Add(yes);
   Action accept=delegate {if(remember.IsChecked==true){Directory.CreateDirectory(Path.GetDirectoryName(preferencePath));File.WriteAllText(preferencePath,"1");}dialog.DialogResult=true;};
   yes.Click+=delegate {accept();};
   dialog.PreviewKeyDown+=delegate(object sender,KeyEventArgs e){if(e.Key==Key.Space && !e.IsRepeat && !remember.IsKeyboardFocused){e.Handled=true;accept();}else if(e.Key==Key.Escape){e.Handled=true;dialog.DialogResult=false;}};
   return dialog.ShowDialog()==true;
  }
  void Save() {
   if(waiting)return;

   try {
    if(Live && !PersistDraft())return;
    if(File.Exists(Path.Combine(folder,"accepted")))File.Delete(Path.Combine(folder,"accepted"));
    File.WriteAllText(Path.Combine(folder,"result.txt"),editor.Text,new UTF8Encoding(false));
    File.WriteAllText(Path.Combine(folder,"tab.txt"),TabSize.ToString());
    File.WriteAllText(Path.Combine(folder,"accepted"),editor.Text==source?"0":"1");
    if(Live){waiting=true;editor.IsReadOnly=true;completed.Visibility=Visibility.Collapsed;status.Text="正在请求写回；请勿操作原选区。";}
    else {allowClose=true;Close();}
   } catch(Exception ex) { MessageBox.Show(this,"保存编辑结果失败："+ex.Message,"列编辑"); }
  }
  sealed class SelectionOverlay : Adorner {
   readonly ColumnFillWindow owner;
   internal SelectionOverlay(TextBox box,ColumnFillWindow window):base(box){owner=window;IsHitTestVisible=false;}
   protected override void OnRender(DrawingContext dc) {
    if(!owner.rectangle)return;
    dc.PushClip(new RectangleGeometry(new Rect(2,2,Math.Max(0,ActualWidth-20),Math.Max(0,ActualHeight-20))));
    for(int row=Math.Min(owner.ar,owner.br);row<=Math.Max(owner.ar,owner.br);row++) {
     Rect r=owner.editor.GetRectFromCharacterIndex(owner.StartOf(row));
     if(r.IsEmpty)continue;
     double left=owner.XAt(row,Math.Min(owner.ac,owner.bc)),right=owner.XAt(row,Math.Max(owner.ac,owner.bc));
     dc.DrawRectangle(new SolidColorBrush(Color.FromArgb(90,70,160,240)),new Pen(Brushes.LightSkyBlue,1),new Rect(left,r.Top,Math.Max(1,right-left),r.Height));
    } dc.Pop();
   }
  }
  internal static string CopyRectangle(string text,int first,int last,int left,int right) {
   var lines=Regex.Split(text,"\r\n|\n|\r");var result=new List<string>();
   for(int row=first;row<=last&&row<lines.Length;row++){
    var expanded=new StringBuilder();int column=0;
    foreach(char c in lines[row]){
     int next=VisualColumn(c.ToString(),column);
     if(c=='\t')expanded.Append(' ',next-column);else expanded.Append(c);column=next;
    }
    string line=expanded.ToString().PadRight(right);
    result.Add(line.Substring(left,right-left));
   }
   return string.Join(Environment.NewLine,result);
  }
  internal static void Split(string line,int column,int tab,out string left,out string right){int width=0;for(int i=0;i<line.Length;i++){if(width==column){left=line.Substring(0,i);right=line.Substring(i);return;}int next=width+(line[i]=='\t'?tab-width%tab:1);if(column<next){left=line.Substring(0,i)+new string(' ',column-width);right=new string(' ',next-column)+line.Substring(i+1);return;}width=next;}left=line+new string(' ',Math.Max(0,column-width));right="";}
  internal static string Transform(string source,string data,int first,int last,int left,int right,int tab,bool skip,out int count){count=0;var parts=Regex.Split(source,"(\r\n|\n|\r)");for(int i=0;i<parts.Length;i+=2){int row=i/2;if(row<first||row>last||(i==parts.Length-1&&parts[i]==""&&i>0)||skip&&string.IsNullOrWhiteSpace(parts[i]))continue;if(data.Length==0 && VisualColumn(parts[i],0)<=left)continue;string a,b,c,d;Split(parts[i],left,tab,out a,out b);Split(parts[i],right,tab,out c,out d);parts[i]=a+data+d;count++;}return string.Concat(parts);}
 }
}
