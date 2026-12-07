;@Ahk2Exe-SetVersion 19.0.0.119
;@Ahk2Exe-SetProductVersion v19.00-Amiya.v119
;; =======================================================
;; 【核心修复】强制脚本以管理员身份运行 (放在脚本最顶部)
;; =======================================================
;Loop, %0%  ; 兼容参数传递
;  params .= A_Space . %A_Index%
;
;if not A_IsAdmin
;{
;   try{
;		Run *RunAs "%A_ScriptFullPath%" %params%
;   }
;   catch{
;       MsgBox, 48, 权限错误, Kedit 需要管理员权限才能控制 VS (管理员模式)。`n请手动右键脚本 -> 以管理员身份运行。
;   }
;   ExitApp
;}

; =======================================================
; Kedit 助手 - 版本由 version.json 生成；请勿手改 CurrentVersion
; =======================================================
#SingleInstance Force
#NoEnv
SendMode Input
SetWorkingDir %A_ScriptDir%
Global CurrentVersion := "v19.00-Amiya.v119"

; 定义配置文件路径
IniFile := A_ScriptDir . "\Kedit_Settings.ini"

; --- 1. 读取或初始化快捷键设置 ---
IniRead, Key_GoToDef,    %IniFile%, Hotkeys, GoToDef,    XButton1
IniRead, Key_ShiftF2,    %IniFile%, Hotkeys, ShiftF2,    XButton2
IniRead, Key_AltF,       %IniFile%, Hotkeys, AltF,       !f
IniRead, Key_CtrlW,		 %IniFile%, Hotkeys, CtrlW, 	 ^w
IniRead, Key_SmartClick, %IniFile%, Hotkeys, SmartClick, ~MButton
IniRead, Key_AltA,       %IniFile%, Hotkeys, AltA,       !a  ; <--- 新增 Alt+A 变量
IniRead, Key_ColumnInsert, %IniFile%, Hotkeys, ColumnInsert, !i  ; [新增代码] --- 列选择批量填入
IniRead, Key_ToggleComment, %IniFile%, Hotkeys, ToggleComment, ^/	; [新增代码] --- 注释/取消注释 (单键切换)
IniRead, Key_SpacesToTabs, %IniFile%, Hotkeys, SpacesToTabs, ^\ ; 行首每 4 个空格转换为 1 个 Tab
IniRead, Key_ClipboardLocate, %IniFile%, Hotkeys, ClipboardLocate, +F1
IniRead, Key_InsertFlowNode, %IniFile%, Hotkeys, InsertFlowNode, !+v
IniRead, Key_RenumberBins, %IniFile%, Hotkeys, RenumberBins, !+b
IniRead, Key_FindClipboard, %IniFile%, Hotkeys, FindClipboard, F1 ; 查找剪贴板内容

; [新增代码] --- Visual Studio 专用快捷键设置
IniRead, Key_VS_Peek,    %IniFile%, Hotkeys, VS_Peek,    MButton
IniRead, Key_VS_Back,    %IniFile%, Hotkeys, VS_Back,    ^b
IniRead, Key_VS_Build,   %IniFile%, Hotkeys, VS_Build,   F7
IniRead, Key_VS_ToggleComment, %IniFile%, Hotkeys, VS_ToggleComment, ^/
IniRead, Key_VS_BookmarkToggle, %IniFile%, Hotkeys, VS_BookmarkToggle, ^F2
IniRead, Key_VS_BookmarkNext, %IniFile%, Hotkeys, VS_BookmarkNext, F2
IniRead, Key_VS_BookmarkPrevious, %IniFile%, Hotkeys, VS_BookmarkPrevious, +F2
IniRead, Key_VS_BookmarkClear, %IniFile%, Hotkeys, VS_BookmarkClear, ^+F2
IniRead, Key_VS_Redo, %IniFile%, Hotkeys, VS_Redo, ^y

; --- Kedit以外的快捷键设置
IniRead, Key_RunPy,      %IniFile%, Hotkeys, RunPy,      F8
IniRead, Key_SafeRobocopy, %IniFile%, Hotkeys, SafeRobocopy, ^+v
IniRead, Key_CtrlQ,      %IniFile%, Hotkeys, CtrlQ,      ^q
IniRead, Path_QuickOpen, %IniFile%, Settings, QuickPath, Z:\misc\testing\ATE\K2

; 读取 OSD 开关设置 (默认开启 = 1)
IniRead, EnableOSD,      %IniFile%, Settings, EnableOSD, 1
IniRead, EnableAutoUpdateCheck, %IniFile%, Settings, EnableAutoUpdateCheck, 0
IniRead, EnableCompanionOSD, %IniFile%, Settings, EnableCompanionOSD, 0
IniRead, CompanionChance, %IniFile%, Settings, CompanionChance, 15
IniRead, CompanionCooldown, %IniFile%, Settings, CompanionCooldown, 15
IniRead, EnableCompanionAnimation, %IniFile%, Settings, EnableCompanionAnimation, 0
IniRead, VSDefinitionAction, %IniFile%, Settings, VSDefinitionAction, GoTo
if (VSDefinitionAction != "GoTo" && VSDefinitionAction != "Peek")
    VSDefinitionAction := "GoTo"
if (CompanionChance != 15 && CompanionChance != 25 && CompanionChance != 50 && CompanionChance != 100)
    CompanionChance := 15
if (CompanionCooldown < 1)
    CompanionCooldown := 15
Global LastSuccessCompanionTick := 0
Global CompanionAnimationFrames := []
Global CompanionAnimationCache := {}
Global CompanionAnimationFrameCount := 0
Global CompanionAnimationActive := false
Global CompanionAnimationStartTick := 0
Global CompanionAnimationLastFrame := -1
Global SmartClickBurstTicks := []
Global HotkeysSuspended := false
Global SilentUpdateCheck := false
Global UpdateCheckSilent := false
Global ConsoleStateAttempts := 0
OnMessage(0x4A, "ReceiveConsoleCommand")
OnExit("CloseOwnedConsole")
SetTimer, PollConsoleCommand, 500

; --- 2. 设置托盘菜单 ---
Menu, Tray, NoStandard
AddKeditMenu("GoToDef", "设置: 默认 侧后键 (Ctrl+B)")
AddKeditMenu("ShiftF2", "设置: 默认 侧前键 (ShiftF2)")
AddKeditMenu("AltF", "设置: 默认 Alt+F (Find in files)")
AddKeditMenu("CtrlW", "设置: 默认 Ctrl+W (关闭窗口)")
AddKeditMenu("AltA", "设置: 默认 Alt+A (另存为)")
AddKeditMenu("ColumnInsert", "设置: 默认 Alt+I (列填入数据)")
AddKeditMenu("ToggleComment", "设置: 默认 Ctrl+/ (注释/取消注释)")
AddKeditMenu("SpacesToTabs", "设置: 默认 Ctrl+\ (行首空格转 Tab)")
AddKeditMenu("ClipboardLocate", "设置: 剪贴板定位文件 (默认 Shift+F1)")
AddKeditMenu("InsertFlowNode", "设置: FLOW 插入测试节点 (默认 Alt+Shift+V)")
AddKeditMenu("RenumberBins", "设置: FLOW Bin 递增编号 (默认 Alt+Shift+B)")
AddKeditMenu("FindClipboard", "设置: 查找剪贴板内容")
AddKeditMenu("SmartClick", "设置: 默认 中键 (跳转至定义)")

; --- Visual Studio 的设置入口
Menu, Tray, Add  ; 分隔线
AddKeditMenu("VS_Peek", "设置: VS 跳转/预览定义 (默认中键)")
AddKeditMenu("VS_Back", "设置: VS 回退 (默认Ctrl+B)")
AddKeditMenu("VS_Build", "设置: VS 生成/Ctrl+B (默认F7)")
AddKeditMenu("VS_ToggleComment", "设置: VS 注释/取消注释 (默认Ctrl+/)")
AddKeditMenu("VS_BookmarkToggle", "设置: VS 建立书签 (默认Ctrl+F2)")
AddKeditMenu("VS_BookmarkNext", "设置: VS 下一个书签 (默认F2)")
AddKeditMenu("VS_BookmarkPrevious", "设置: VS 上一个书签 (默认Shift+F2)")
AddKeditMenu("VS_BookmarkClear", "设置: VS 清除书签 (默认Ctrl+Shift+F2)")
AddKeditMenu("VS_Redo", "设置: VS 重做 (默认Ctrl+Y)")

; --- Kedit 以外的设置入口
Menu, Tray, Add  ; 分隔线
Menu, Tray, Add, 设置: 默认 F8 (运行Py脚本), SetKey_RunPy
AddKeditMenu("SafeRobocopy", "设置: 安全批量复制 (默认 Ctrl+Shift+V)")
Menu, Tray, Add, 设置: 快速打开路径/目标 (键位与路径), SetQuickOpen_All
Menu, Tray, Add, Pause：屏蔽/恢复快捷键, ToggleManagedHotkeys

; OSD 开关菜单项
Menu, CompanionChanceMenu, Add, 低频（15％）, SetCompanionChance15
Menu, CompanionChanceMenu, Add, 标准（25％）, SetCompanionChance25
Menu, CompanionChanceMenu, Add, 较多（50％）, SetCompanionChance50
Menu, CompanionChanceMenu, Add, 每次（100％）, SetCompanionChance100
UpdateCompanionChanceMenu()
Menu, CompanionPreviewMenu, Add, 成功表情, PreviewCompanionSuccess
Menu, CompanionPreviewMenu, Add, 疑惑表情, PreviewCompanionQuestion
Menu, CompanionPreviewMenu, Add, 处理中表情, PreviewCompanionBusy
Menu, CompanionPreviewMenu, Add, 亚托莉猫猫动画, PreviewAtriCatAnimation
Menu, CompanionPreviewMenu, Add, Alt+F 搜索动画, PreviewAltFAnimation
Menu, CompanionPreviewMenu, Add, 中键四连击动画, PreviewSmartClickBurstAnimation

Menu, Tray, Add  ; 分隔线
Menu, Tray, Add, 开启屏幕操作提示 (OSD), ToggleOSD
if (EnableOSD = 1)
    Menu, Tray, Check, 开启屏幕操作提示 (OSD)
else
    Menu, Tray, Uncheck, 开启屏幕操作提示 (OSD)
Menu, Tray, Add, 开启陪伴表情 (OSD), ToggleCompanionOSD
if (EnableCompanionOSD = 1)
    Menu, Tray, Check, 开启陪伴表情 (OSD)
else
    Menu, Tray, Uncheck, 开启陪伴表情 (OSD)
Menu, Tray, Add, 表情出现频率, :CompanionChanceMenu
Menu, Tray, Add, 启用亚托莉猫猫动画, ToggleCompanionAnimation
if (EnableCompanionAnimation = 1)
    Menu, Tray, Check, 启用亚托莉猫猫动画
else
    Menu, Tray, Uncheck, 启用亚托莉猫猫动画
Menu, Tray, Add, 预览陪伴表情, :CompanionPreviewMenu
Menu, Tray, Add, 恢复默认快捷键设置, RestoreDefaults
Menu, Tray, Add  ; 分隔线
Menu, Tray, Add, 启动 MSTSC 监控, LaunchMSTSCMonitor
Menu, Tray, Add, 打开 Kedit 中控, LaunchKeditConsole
Menu, Tray, Add, 检查更新, CheckForUpdate
Menu, Tray, Add, 自动检查更新, ToggleAutoUpdateCheck
if (EnableAutoUpdateCheck = 1)
    Menu, Tray, Check, 自动检查更新
else
    Menu, Tray, Uncheck, 自动检查更新
Menu, Tray, Add, 关于 Kedit 助手, ShowAboutGui
Menu, Tray, Add  ; 分隔线
Menu, Tray, Add, 重启脚本, ReloadScript
Menu, Tray, Add, 退出, ExitScript

Global IsCheckingUpdate := false
Global TargetMB := 205

; 窗口同步句柄
Global hMainBg := 0
Global hCard := 0
Global OffsetX := 0
Global OffsetY := 0

; [重连机制变量]
Global CheckStartTime := 0
Global WaitingGuiShown := false
Global CheckerPID := 0
Global RetryCount := 0
Global MaxRetries := 2

; ★ MPV 进程管理数组
Global MPV_PIDs := {}

; 本地统计不依赖中控、OSD 或网络。
UsageInitialize()
OnExit("UsageExit")
SetTimer, UsageFlushTimer, 2000

; --- 3. 激活动态快捷键 ---
Global StartupHotkeysOK := true
UpdateHotkeys()
SetTimer, ConfirmUpdateStartup, -100
SchedulePreviousCleanup()

; =======================================================
; 原有的注册表逻辑
; =======================================================
extensionsModified := false
if (!extensionsModified) {
    RegRead, showExtensions, HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced, HideFileExt
    if (showExtensions = 1) {
        RegWrite, REG_DWORD, HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced, HideFileExt, 0
        MsgBox, File extensions are now Enabled.`nIf the file extension is not displayed, please Refresh.
    }
    extensionsModified := true
}

; 脚本启动后 300ms 开始后台预释放资源，避免开界面时才触发 FileInstall 的 I/O 卡顿
SetTimer, PreinstallAssets, -300
if (EnableAutoUpdateCheck = 1) {
    SetTimer, AutoCheckForUpdateInitial, -30000
    SetTimer, AutoCheckForUpdate, 21600000
}
return

; =======================================================
; 辅助菜单标签
; =======================================================
ReloadScript:
    Gosub, KillAllMpv
    Reload
return

ExitScript:
    Gosub, KillAllMpv
ExitApp
return

KillAllMpv:
    for pid, val in MPV_PIDs {
        Process, Close, %pid%
    }
    MPV_PIDs := {}
return

; =======================================================
; 后台预释放资源 (脚本启动 300ms 后异步执行)
; 将 mpv.exe 和视频素材提前写入 Temp，
; 避免首次打开设置/更新界面时 FileInstall 造成卡顿
; =======================================================
PreinstallAssets:
    ; 更新三套视频由 WPF 内嵌与按需释放，不再重复打包或在 AHK 启动时解压。
    GetTempPath("mpv.exe")
    GetTempPath("side.mp4")
    GetTempPath("logo.png")
    GetTempPath("btn_yellow.png")
    GetTempPath("companion_success.png")
    GetTempPath("companion_question.png")
    GetTempPath("companion_busy.png")
    ; 默认关闭动画时不解压 30 帧；启用后预热，首次播放更顺畅。
    if (EnableCompanionOSD && EnableCompanionAnimation) {
        EnsureCompanionAnimationFrames()
        EnsureCompanionAnimationFrames("atri2")
        EnsureCompanionAnimationFrames("atri3")
    }
return

; =======================================================
; 恢复默认设置
; =======================================================
RestoreDefaults:
    MsgBox, 36, 确认操作, 是否确定要将所有快捷键恢复为初始默认值？`n(您当前的自定义设置将会丢失),
    IfMsgBox, No
        return

    ;确保下方热键对所有窗口生效
    Hotkey, IfWinActive
    try {
        ; 注册 Ctrl+Q (快速打开目录) 为全局热键
        SetCompatibleHotkey(Key_CtrlQ, "Label_CtrlQ", "On")
    } catch e {
        MsgBox, 16, 错误, 无法注册全局快捷键 (%Key_CtrlQ%)
    }

    Hotkey, IfWinActive, ahk_exe kedit.exe
    try {
        SetCompatibleHotkey(Key_GoToDef, "", "Off")
        SetCompatibleHotkey(Key_ShiftF2, "", "Off")
        SetCompatibleHotkey(Key_AltF, "", "Off")
        SetCompatibleHotkey(Key_CtrlW, "", "Off")
        SetCompatibleHotkey(Key_SmartClick, "", "Off")
        SetCompatibleHotkey(Key_ColumnInsert, "", "Off")
        SetCompatibleHotkey(Key_ToggleComment, "", "Off")
        SetCompatibleHotkey(Key_SpacesToTabs, "", "Off")
        SetCompatibleHotkey(Key_InsertFlowNode, "", "Off")
        SetCompatibleHotkey(Key_RenumberBins, "", "Off")
        SetCompatibleHotkey(Key_FindClipboard, "", "Off")
    }

    Hotkey, IfWinActive, ahk_class CabinetWClass
    try {
        SetCompatibleHotkey(Key_RunPy, "", "Off")
        SetCompatibleHotkey(Key_SafeRobocopy, "", "Off")
    }

    Hotkey, IfWinActive, ahk_exe devenv.exe
    try {
        SetCompatibleHotkey(Key_VS_BookmarkToggle, "", "Off")
        SetCompatibleHotkey(Key_VS_BookmarkNext, "", "Off")
        SetCompatibleHotkey(Key_VS_BookmarkPrevious, "", "Off")
        SetCompatibleHotkey(Key_VS_BookmarkClear, "", "Off")
        SetCompatibleHotkey(Key_VS_Redo, "", "Off")
    }

    Key_GoToDef    := "XButton1"
    Key_ShiftF2    := "XButton2"
    Key_AltF       := "!f"
    Key_CtrlW 	   := "^w"
    Key_AltA       := "!a"        ; <--- 重置为默认值
    Key_ColumnInsert := "!i"      ; [新增代码]
    Key_SmartClick := "~MButton"
    Key_RunPy      := "F8"
    Key_SafeRobocopy := "^+v"
    Key_ToggleComment := "^/"  ; <--- 恢复默认值
    Key_SpacesToTabs := "^\"
    SetLocateContext()
    SetCompatibleHotkey(Key_ClipboardLocate, "", "Off")
    Hotkey, IfWinActive
    Key_ClipboardLocate := "+F1"
    Key_InsertFlowNode := "!+v"
    Key_RenumberBins := "!+b"
    Key_FindClipboard := "F1"
    Key_VS_ToggleComment := "^/"
    Key_VS_BookmarkToggle := "^F2"
    Key_VS_BookmarkNext := "F2"
    Key_VS_BookmarkPrevious := "+F2"
    Key_VS_BookmarkClear := "^+F2"
    Key_VS_Redo := "^y"
    VSDefinitionAction := "GoTo"

    IniWrite, %Key_GoToDef%,    %IniFile%, Hotkeys, GoToDef
    IniWrite, %Key_ShiftF2%,    %IniFile%, Hotkeys, ShiftF2
    IniWrite, %Key_AltF%,       %IniFile%, Hotkeys, AltF
    IniWrite, %Key_CtrlW%, 		%IniFile%, Hotkeys, CtrlW
    IniWrite, %Key_AltA%, %IniFile%, Hotkeys, AltA
    IniWrite, %Key_ColumnInsert%, %IniFile%, Hotkeys, ColumnInsert ; [新增代码]
    IniWrite, %Key_SmartClick%, %IniFile%, Hotkeys, SmartClick
    IniWrite, %Key_RunPy%,      %IniFile%, Hotkeys, RunPy
    IniWrite, %Key_SafeRobocopy%, %IniFile%, Hotkeys, SafeRobocopy
    IniWrite, %Key_ToggleComment%, %IniFile%, Hotkeys, ToggleComment ; <--- 写入 INI
    IniWrite, %Key_SpacesToTabs%, %IniFile%, Hotkeys, SpacesToTabs
    IniWrite, %Key_ClipboardLocate%, %IniFile%, Hotkeys, ClipboardLocate
    IniWrite, %Key_InsertFlowNode%, %IniFile%, Hotkeys, InsertFlowNode
    IniWrite, %Key_RenumberBins%, %IniFile%, Hotkeys, RenumberBins
    IniWrite, %Key_FindClipboard%, %IniFile%, Hotkeys, FindClipboard
    IniWrite, %Key_VS_ToggleComment%, %IniFile%, Hotkeys, VS_ToggleComment
    IniWrite, %Key_VS_BookmarkToggle%, %IniFile%, Hotkeys, VS_BookmarkToggle
    IniWrite, %Key_VS_BookmarkNext%, %IniFile%, Hotkeys, VS_BookmarkNext
    IniWrite, %Key_VS_BookmarkPrevious%, %IniFile%, Hotkeys, VS_BookmarkPrevious
    IniWrite, %Key_VS_BookmarkClear%, %IniFile%, Hotkeys, VS_BookmarkClear
    IniWrite, %Key_VS_Redo%, %IniFile%, Hotkeys, VS_Redo
    IniWrite, %VSDefinitionAction%, %IniFile%, Settings, VSDefinitionAction

    UpdateHotkeys()
    MsgBox, 64, 成功, 所有快捷键已恢复为默认设置！
return

; =======================================================
; 核心逻辑标签 (集成 OSD)
; =======================================================
Label_GoToDef:
    UsageHit("GoToDef")
    ShowOSD("Back To Edit Point")
    Send ^b
return

Label_ShiftF2:
    UsageHit("ShiftF2")
    ShowOSD("Previous Bookmark")
    Send +{F2}
return

Label_AltF:
    UsageHit("AltF")
    ; frames3 一轮为 44×30ms，提示稍长于一轮，确保末尾画面也能看到。
    ShowOSD("Find in Files", 1500, "atri3")
    Send !tn
return

Label_CtrlW:
    UsageHit("CtrlW")
    ShowOSD("Close Window")
    Send !fc  ; 恢复为 Kedit 的关闭窗口菜单指令 (File -> Close)
return

Label_AltA:  ; <--- 新增 Alt+A 逻辑标签
    UsageHit("AltA")
    ShowOSD("Action: Alt+F+A")
    Send !fa
return

Label_FindClipboard:
    UsageHit("FindClipboard")
    ShowOSD("Find Clipboard Text")
    SendInput, ^f
    Sleep, 10
    SendInput, ^v
    Sleep, 10
    SendInput, {Enter}
return

; =======================================================
; 按 4 列制表位整理所选文本的行首缩进，并保持正文的视觉列不变
; =======================================================
; Predicate registration keeps the native key untouched outside supported lists.
SetLocateContext() {
    Hotkey, If, % Func("ClipboardLocateTarget")
}
SetConsoleHotkeyContext(Context) {
    if (Context = "ClipboardLocate")
        SetLocateContext()
    else
        Hotkey, IfWinActive, %Context%
}
ClipboardLocateTarget() {
    WinGet, Window, ID, A
    WinGet, Process, ProcessName, ahk_id %Window%
    ControlGetFocus, Focus, ahk_id %Window%
    if (Process = "kedit.exe") {
        if (!RegExMatch(Focus, "^SysTreeView32[123]$"))
            return 0
    } else if (Process = "explorer.exe") {
        WinGetClass, Class, ahk_id %Window%
        if (Class != "CabinetWClass" || !RegExMatch(Focus, "^(DirectUIHWND|SysListView32)[0-9]+$"))
            return 0
    } else
        return 0
    ControlGet, Target, Hwnd,, %Focus%, ahk_id %Window%
    if (Process = "explorer.exe") {
        Parent := Target, Found := false
        Loop, 12 {
            WinGetClass, Class, ahk_id %Parent%
            if (Class = "SHELLDLL_DefView") {
                Found := true
                break
            }
            Parent := DllCall("GetParent", "Ptr", Parent, "Ptr")
            if (!Parent)
                break
        }
        if (!Found)
            return 0
    }
    return Target
}
Label_ClipboardLocate:
    LocateClipboardInList()
return

LocateClipboardInList() {
    global ClipboardLocateBusy
    if (ClipboardLocateBusy)
        return
    ClipboardLocateBusy := true
    try {
        Target := ClipboardLocateTarget()
        if (!Target)
            return
        UsageHit("ClipboardLocate")
        if (DllCall("IsClipboardFormatAvailable", "UInt", 15)) {
            ShowOSD("请复制单行文件名，而不是文件本身")
            return
        }
        LocateText := Trim(Clipboard, " `t")
        if (LocateText = "" || RegExMatch(LocateText, "[\x00-\x1F\x7F]") || StrLen(LocateText) > 260) {
            ShowOSD("请复制单行文件名（不超过 260 个字符）")
            return
        }
        ; Release modifiers before typing; never paste, press Enter or alter clipboard.
        KeyWait, Shift
        KeyWait, Ctrl
        KeyWait, Alt
        KeyWait, LWin
        KeyWait, RWin
        if (ClipboardLocateTarget() != Target)
            return
        Loop, Parse, LocateText
        {
            if (ClipboardLocateTarget() != Target)
                break
            ; Address the original list directly, so a focus change cannot type into code.
            Result := 0
            Sent := DllCall("SendMessageTimeout", "Ptr", Target, "UInt", 0x102, "Ptr", Asc(A_LoopField), "Ptr", 1, "UInt", 2, "UInt", 100, "PtrP", Result, "Ptr")
            if (!Sent)
                break
        }
    } finally {
        ClipboardLocateBusy := false
    }
}

Label_InsertFlowNode:
    FlowInsertTrace("hotkey received; busy=" . InsertFlowBusy)
    if (InsertFlowBusy) {
        ShowOSD("FLOW 插入：上一轮尚未完成", 1800)
        return
    }
    InsertFlowBusy := true
    UsageToken_InsertFlowNode := UsageHit("InsertFlowNode")
    SetTimer, ProcessInsertFlowNode, -1
return

ProcessInsertFlowNode:
    try {
        InsertFlowAtCaret()
    } catch e {
        FlowInsertTrace("error: " . e.Message . "; command=" . e.What . "; extra=" . e.Extra . "; line=" . e.Line)
        ShowOSD("FLOW 插入失败：" . e.Message, 3500)
    } finally {
        InsertFlowBusy := false
        FlowInsertTrace("finished")
    }
return

FlowInsertTrace(Message) {
    FileCreateDir, %A_Temp%\Kedit
    FileAppend, % A_Now . "." . A_MSec . " pid=" . DllCall("GetCurrentProcessId") . " " . Message . "`r`n", %A_Temp%\Kedit\flow-insert.log, UTF-8
}

FlowTextShape(Text) {
    ; Keep separators/whitespace only, never write proprietary node names to logs.
    Text := RegExReplace(Text, "[A-Za-z_][A-Za-z0-9_]*", "N")
    Text := RegExReplace(Text, "[0-9]", "#")
    Text := StrReplace(StrReplace(StrReplace(StrReplace(Text, "`r", "<CR>"), "`n", "<LF>"), "`t", "<TAB>"), " ", ".")
    return SubStr(Text,1,300)
}

BuildFlowInsertion(Prefix, Suffix, Name) {
    ; The caret defines column two; discard whitespace ahead of it.
    ; Include the original whitespace only when locating the failure Bin column.
    RegExMatch(Suffix, "^[ \t]*", Leading)
    Suffix := SubStr(Suffix, StrLen(Leading) + 1)

    if (!RegExMatch(Name, "^[A-Za-z_][A-Za-z0-9_]*$"))
        return ""
    if (!RegExMatch(Prefix, "^([ \t]*)([A-Za-z_][A-Za-z0-9_]*)([ \t]*,[ \t]*)$", Head))
        return ""
    if (!RegExMatch(Suffix, "^([A-Za-z_][A-Za-z0-9_]*)([ \t]*,[ \t]*)(Bin[0-9]+)([ \t]*;[ \t]*)(//[^\r\n]*)?$", Tail))
        return ""
    SecondColumn := FlowVisualColumn(Prefix)
    BinColumn := FlowVisualColumn(Prefix . Leading . Tail1 . Tail2)
    Changed := Name . RegExReplace(Tail2, "[ \t]+$", "")
    Changed .= FlowColumnPadding(FlowVisualColumn(Prefix . Changed), BinColumn)
    Inserted := Head1 . Name . RegExReplace(Head3, "[ \t]+$", "")
    Inserted .= FlowColumnPadding(FlowVisualColumn(Inserted), SecondColumn)
    Inserted .= Tail1 . RegExReplace(Tail2, "[ \t]+$", "")
    Inserted .= FlowColumnPadding(FlowVisualColumn(Inserted), BinColumn)
    return Changed . Tail3 . Tail4 . Tail5 . "`r`n" . Inserted . "Bin31;"
}

FlowVisualColumn(Text) {
    Column := 0
    Loop, Parse, Text
        Column += (A_LoopField = "`t") ? 4 - Mod(Column, 4) : 1
    return Column
}

FlowColumnPadding(Column, Target) {
    if (Column >= Target)
        return " "
    Padding := ""
    while (Column < Target) {
        Step := 4 - Mod(Column, 4)
        if (Column + Step <= Target) {
            Padding .= "`t"
            Column += Step
        } else {
            Padding .= " "
            Column++
        }
    }
    return Padding
}

SetFlowClipboard(ByRef Value) {
    Loop, 5 {
        try {
            Clipboard := Value
            return
        } catch clipboardError {
            FlowInsertTrace("clipboard write retry=" . A_Index . "; command=" . clipboardError.What)
            if (A_Index = 5)
                throw clipboardError
            Sleep, 60
        }
    }
}

InsertFlowAtCaret() {
    global UsageToken_InsertFlowNode
    if (!WinActive("ahk_exe kedit.exe")) {
        FlowInsertTrace("aborted: Kedit not active")
        ShowOSD("FLOW 插入取消：Kedit 已失去焦点", 2000)
        return
    }
    FlowInsertTrace("processing")
    Name := Trim(Clipboard, " `t`r`n")
    if (!RegExMatch(Name, "^[A-Za-z_][A-Za-z0-9_]*$")) {
        ShowOSD("剪贴板必须是单个测试名称")
        return
    }
    FlowInsertTrace("clipboard name validated")
    FlowInsertTrace("saving clipboard")
    Saved := ClipboardAll
    FlowInsertTrace("clipboard saved")
    Window := WinExist("A")
    try {
        SendInput, {Blind}{LCtrl Up}{RCtrl Up}{LAlt Up}{RAlt Up}{LShift Up}{RShift Up}
        SetFlowClipboard("")
        FlowInsertTrace("selecting suffix")
        SendInput, +{End}^c
        ClipWait, 0.7
        CopyTimedOut := ErrorLevel
        if (!WinActive("ahk_id " . Window))
            return
        if (CopyTimedOut) {
            SendInput, {Left}
            ShowOSD("请将光标放在第二列节点名称前")
            return
        }
        FlowInsertTrace("suffix copied")
        Suffix := Clipboard
        ; Read the full row from explicit boundaries. Left/Right do not reliably
        ; collapse a Kedit selection to its anchor (unlike a standard Edit control).
        Suffix := RTrim(Suffix, "`r`n")
        FlowInsertTrace("selecting full row")
        SendInput, {Home}{Home}+{End}
        SetFlowClipboard("")
        SendInput, ^c
        ClipWait, 0.7
        RowTimedOut := ErrorLevel
        FullRow := RowTimedOut ? "" : RTrim(Clipboard, "`r`n")
        if (!WinActive("ahk_id " . Window))
            return
        PrefixLength := StrLen(FullRow)-StrLen(Suffix)
        Prefix := PrefixLength >= 0 ? SubStr(FullRow, 1, PrefixLength) : ""
        BoundaryOK := !RowTimedOut && PrefixLength >= 0 && SubStr(FullRow, PrefixLength+1) == Suffix
        FlowInsertTrace("row boundary=" . BoundaryOK . "; prefix=" . FlowTextShape(Prefix) . "; suffix=" . FlowTextShape(Suffix))
        Result := BoundaryOK ? BuildFlowInsertion(Prefix, Suffix, Name) : ""
        if (Result = "") {
            ; Leave the document unchanged; collapse the probe selection.
            SendInput, {Home}{Home}
            if (BoundaryOK && PrefixLength > 0)
                SendInput, {Right %PrefixLength%}
            ShowOSD("FLOW 行读取不匹配，未修改；请提供最新诊断日志", 2500)
            return
        }
        SetFlowClipboard(Prefix . Result)
        ; Clipboard retries can yield: do not paste into a newly focused window.
        if (!WinActive("ahk_id " . Window)) {
            FlowInsertTrace("aborted: focus changed before paste")
            return
        }
        SendInput, ^v
        Sleep, 200
    UsageHit("InsertFlowNode", true, UsageToken_InsertFlowNode)
        ShowOSD("已插入节点: " . Name)
    } finally {
        try {
            SetFlowClipboard(Saved)
            FlowInsertTrace("clipboard restored")
        } catch restoreError {
            FlowInsertTrace("clipboard restore failed: " . restoreError.Message . "; command=" . restoreError.What)
            ShowOSD("剪贴板恢复失败，请查看诊断日志", 3000)
        }
    }
}

Label_RenumberBins:
    if (IsRenumberBinsBusy) {
        ShowOSD("正在转换缩进，请稍候...")
        return
    }

    IsRenumberBinsBusy := true
    UsageToken_RenumberBins := UsageHit("RenumberBins")
    SetTimer, ProcessRenumberBins, -1
return

ProcessRenumberBins:
    ; 从热键线程中剥离后释放修饰键，避免 Ctrl 处于按下状态干扰复制/粘贴。
    SendInput, {Blind}{LCtrl Up}{RCtrl Up}{LAlt Up}{RAlt Up}{LShift Up}{RShift Up}

    if (!WinActive("ahk_exe kedit.exe")) {
        IsRenumberBinsBusy := false
        return
    }
    RenumberBins_Window := WinExist("A")
    RenumberBins_ClipSaved := ClipboardAll
    Clipboard := ""

    BlockInput, On
    SendInput, ^c
    BlockInput, Off

    SendInput, {Blind}{LCtrl Up}{RCtrl Up}{LAlt Up}{RAlt Up}{LShift Up}{RShift Up}
    ClipWait, 2.0
    if (ErrorLevel) {
        Clipboard := RenumberBins_ClipSaved
        IsRenumberBinsBusy := false
        ShowOSD("未选中文本或复制超时")
        return
    }

    RenumberBins_Source := Clipboard
    RenumberBins_Result := RenumberFlowBins(RenumberBins_Source, RenumberBins_TabCount)

    if (RenumberBins_TabCount = 0) {
        Clipboard := RenumberBins_ClipSaved
        IsRenumberBinsBusy := false
        ShowOSD("没有需要重新编号的 Bin")
        return
    }

    if (!WinActive("ahk_id " . RenumberBins_Window)) {
        Clipboard := RenumberBins_ClipSaved
        IsRenumberBinsBusy := false
        return
    }
    Clipboard := RenumberBins_Result
    Sleep, 30

    BlockInput, On
    SendInput, ^v
    Sleep, 120
    BlockInput, Off

    SendInput, {Blind}{LCtrl Up}{RCtrl Up}{LAlt Up}{RAlt Up}{LShift Up}{RShift Up}
    UsageHit("RenumberBins", true, UsageToken_RenumberBins)
    ShowOSD("FLOW Bin 编号: " . RenumberBins_TabCount . " 处")
    SetTimer, RestoreRenumberBinsClipboard, -150
return

RestoreRenumberBinsClipboard:
    ; 若用户在后台恢复前主动复制了其他内容，则保留用户的新剪贴板。
    if (Clipboard = RenumberBins_Result)
        Clipboard := RenumberBins_ClipSaved
    RenumberBins_ClipSaved := ""
    IsRenumberBinsBusy := false
return


RenumberFlowBins(Text, ByRef Changed) {
    Changed := 0
    ; Mask comments and quoted strings without changing character offsets/newlines.
    Mask := Text
    Pattern := "s)/\*.*?(?:\*/|$)|//[^\r\n]*|""(?:\\.|[^""\\])*""|'(?:\\.|[^'\\])*'"
    Pos := 1
    while (Found := RegExMatch(Mask, Pattern, Token, Pos)) {
        Blank := RegExReplace(Token, "[^\r\n]", " ")
        Mask := SubStr(Mask, 1, Found-1) . Blank . SubStr(Mask, Found+StrLen(Token))
        Pos := Found+StrLen(Token)
    }
    Next := 4, Offset := 1, Result := ""
    Loop, Parse, Mask, `n
    {
        Line := A_LoopField
        Original := SubStr(Text, Offset, StrLen(Line))
        if (RegExMatch(Line, "^\s*FLOW\b"))
            Next := 4
        if (RegExMatch(Line, "O)\bBin([0-9]+)(?=[ \t]*;[ \t\r]*$)", Match)) {
            Value := Next++
            if (Match.Value(1) != "" . Value) {
                Original := SubStr(Original,1,Match.Pos(1)-1) . Value . SubStr(Original,Match.Pos(1)+Match.Len(1))
                Changed++
            }
        }
        Result .= Original
        Offset += StrLen(Line)
        if (Offset <= StrLen(Text)) {
            Result .= "`n"
            Offset++
        }
    }
    return Result
}

Label_SpacesToTabs:
    if (IsSpacesToTabsBusy) {
        ShowOSD("正在转换缩进，请稍候...")
        return
    }

    IsSpacesToTabsBusy := true
    UsageToken_SpacesToTabs := UsageHit("SpacesToTabs")
    SetTimer, ProcessSpacesToTabs, -1
return

ProcessSpacesToTabs:
    ; 从热键线程中剥离后释放修饰键，避免 Ctrl 处于按下状态干扰复制/粘贴。
    SendInput, {Blind}{LCtrl Up}{RCtrl Up}{LAlt Up}{RAlt Up}{LShift Up}{RShift Up}

    SpacesToTabs_ClipSaved := ClipboardAll
    Clipboard := ""

    BlockInput, On
    SendInput, ^c
    BlockInput, Off

    SendInput, {Blind}{LCtrl Up}{RCtrl Up}{LAlt Up}{RAlt Up}{LShift Up}{RShift Up}
    ClipWait, 2.0
    if (ErrorLevel) {
        Clipboard := SpacesToTabs_ClipSaved
        IsSpacesToTabsBusy := false
        ShowOSD("未选中文本或复制超时")
        return
    }

    SpacesToTabs_Source := Clipboard
    SpacesToTabs_Result := ConvertLeadingSpacesToTabs(SpacesToTabs_Source, SpacesToTabs_TabCount, SpacesToTabs_LineCount)

    if (SpacesToTabs_TabCount = 0) {
        Clipboard := SpacesToTabs_ClipSaved
        IsSpacesToTabsBusy := false
        ShowOSD("行首缩进无需整理")
        return
    }

    Clipboard := SpacesToTabs_Result
    Sleep, 30

    BlockInput, On
    SendInput, ^v
    Sleep, 120
    BlockInput, Off

    SendInput, {Blind}{LCtrl Up}{RCtrl Up}{LAlt Up}{RAlt Up}{LShift Up}{RShift Up}
    UsageHit("SpacesToTabs", true, UsageToken_SpacesToTabs)
    ShowOSD("缩进整理: " . SpacesToTabs_LineCount . " 行 / " . SpacesToTabs_TabCount . " 个 Tab")
    SetTimer, RestoreSpacesToTabsClipboard, -150
return

RestoreSpacesToTabsClipboard:
    ; 若用户在后台恢复前主动复制了其他内容，则保留用户的新剪贴板。
    if (Clipboard = SpacesToTabs_Result)
        Clipboard := SpacesToTabs_ClipSaved
    SpacesToTabs_ClipSaved := ""
    IsSpacesToTabsBusy := false
return

ConvertLeadingSpacesToTabs(Text, ByRef ConvertedTabs, ByRef ConvertedLines) {
    TabSize := 4
    ConvertedTabs := 0
    ConvertedLines := 0
    Result := ""
    Lines := StrSplit(Text, "`n")

    for LineIndex, CurrentLine in Lines {
        ; StrSplit 保留了 Windows 换行中的 `r，先暂时移除以正确识别纯空行。
        CarriageReturn := ""
        if (SubStr(CurrentLine, 0) = "`r") {
            CarriageReturn := "`r"
            LineBody := SubStr(CurrentLine, 1, -1)
        } else {
            LineBody := CurrentLine
        }

        PrefixLength := 0
        VisualColumn := 0
        LineLength := StrLen(LineBody)

        Loop, %LineLength% {
            PrefixChar := SubStr(LineBody, A_Index, 1)
            if (PrefixChar = " ") {
                VisualColumn++
            } else if (PrefixChar = "`t") {
                VisualColumn += TabSize - Mod(VisualColumn, TabSize)
            } else {
                break
            }
            PrefixLength++
        }

        ; 没有正文的纯空行保持原样，避免产生无意义的隐藏修改。
        if (PrefixLength < LineLength) {
            TabsForLine := Floor(VisualColumn / TabSize)
            SpacesForLine := Mod(VisualColumn, TabSize)
            NewPrefix := ""

            Loop, %TabsForLine%
                NewPrefix .= "`t"
            Loop, %SpacesForLine%
                NewPrefix .= " "

            OldPrefix := SubStr(LineBody, 1, PrefixLength)
            if (NewPrefix != OldPrefix) {
                LineBody := NewPrefix . SubStr(LineBody, PrefixLength + 1)
                ConvertedTabs += TabsForLine
                ConvertedLines++
            }
        }

        CurrentLine := LineBody . CarriageReturn

        if (LineIndex > 1)
            Result .= "`n"
        Result .= CurrentLine
    }

    return Result
}

; 此条件变体在启动时预先建立，优先于随后动态注册的编辑器中键变体。
; ~ 保留原始按下与松开，不用 SendInput 模拟一次点击。
#If PetOwnsMiddleButton()
~MButton::return
#If

PetOwnsMiddleButton() {
    MouseGetPos,,, PetMouseHwnd
    if (!PetMouseHwnd)
        return false
    PetRoot := DllCall("GetAncestor", "Ptr", PetMouseHwnd, "UInt", 2, "Ptr")
    WinGetTitle, PetTitle, ahk_id %PetRoot%
    if (PetTitle != "Kedit Live2D 桌宠")
        return false
    WinGet, PetProcess, ProcessName, ahk_id %PetRoot%
    WinGet, PetStyle, ExStyle, ahk_id %PetRoot%
    ; WS_EX_TRANSPARENT：穿透开启时不接管，让下方应用继续处理。
    return (PetProcess = "Kedit.Console.exe" && !(PetStyle & 0x20))
}

Label_SmartClick:
    UsageHit("SmartClick")
    ; =======================================================
    ; 【极速模式】BlockInput + 强制逻辑释放
    ; =======================================================

    ; 1. 提升线程优先级，确保中间不被其他定时器打断
    Critical

    ; 4 次中键快捷键触发落在同一个 6 秒窗口内时，给本次提示指定专属动画。
    SmartClickCompanionCue := RegisterSmartClickBurst(A_TickCount) ? "atri2" : ""

    ; 2. 【核心回答】开启输入阻断
    ; 这会屏蔽键盘和鼠标的物理输入，防止您在脚本执行期间的微操作干扰逻辑
    BlockInput, On

    ; 3. 【解决死锁的更优解】
    ; 不等待物理按键松开，而是直接发送一个逻辑“弹起”信号。
    ; 这告诉 Windows：“中键已经松开了”（哪怕您的手还按着）。
    ; 这能瞬间消除“中键+右键”的冲突状态，且零延迟。
    if (InStr(A_ThisHotkey, "MButton"))
        SendInput {MButton Up}

    ; --- 原有业务逻辑 (保持不变) ---
    delay := 2
    if (A_PriorHotkey <> A_ThisHotkey or A_TimeSincePriorHotkey > 300)
    {
        SendInput {RButton}
        WinGetTitle, winTitle, A

        if (InStr(winTitle, "Boya_patterns") or InStr(winTitle, "Boya2_patterns2"))
        {
            ShowOSD("Smart: Up x 3", 1200, SmartClickCompanionCue)
            Sleep, delay
            SendInput {Up 3}
        }
        else if !(InStr(winTitle, ".kpl"))
        {
            ShowOSD("Smart: Up x 2", 1200, SmartClickCompanionCue)
            Sleep, delay
            SendInput {Up 2}
        }
        else if (InStr(winTitle, ".kpl"))
        {
            ShowOSD("Smart: Up x 1", 1200, SmartClickCompanionCue)
            Sleep, delay
            SendInput {Up 1}
        }
        ProcessKeditWindow(winTitle, delay)
    }
    else
    {
        WinGetTitle, winTitle, A
        if (InStr(winTitle, ".kpl"))
        {
            SendInput {RButton}
            ShowOSD("Smart: Double (Up 1)", 1200, SmartClickCompanionCue)
            Sleep, delay
            SendInput {Up 1}
            ProcessKeditWindow(winTitle, delay)
        }
        else
        {
            SendInput {RButton}
            ShowOSD("Smart: Double (Up 3)", 1200, SmartClickCompanionCue)
            Sleep, delay
            SendInput {Up 3}
            ProcessKeditWindow(winTitle, delay)
        }
    }

    ; 4. 解除输入阻断，恢复正常控制
    BlockInput, Off
return

RegisterSmartClickBurst(CurrentTick, RequiredClicks := 4, WindowMs := 6000) {
    global SmartClickBurstTicks
    RecentTicks := []
    for _, Tick in SmartClickBurstTicks {
        if (CurrentTick >= Tick && CurrentTick - Tick <= WindowMs)
            RecentTicks.Push(Tick)
    }
    RecentTicks.Push(CurrentTick)
    if (RecentTicks.Length() >= RequiredClicks) {
        SmartClickBurstTicks := []
        return true
    }
    SmartClickBurstTicks := RecentTicks
    return false
}

; [新增代码] =======================================================
; 多行列编辑：保留原选区、直接编辑、Tab 制表位与写回复核
; =======================================================
Label_ColumnInsert:
    if (ColumnFillBusy)
        return
    ColumnFillBusy := true
    try {
        ColumnFillStart()
    } catch e {
        ShowOSD("列填入未完成：" . e.Message)
    } finally {
        ColumnFillBusy := false
    }
return

ColumnFillStart() {
    global
    local saved, picked, count, owner, source, result, changed, folder, helper, helperDir, exitCode, editorPid, writeError
    owner := WinExist("A")
    if !WinActive("ahk_exe kedit.exe")
        return
    UsageHit("ColumnInsert")
    saved := ClipboardAll
    try {
        KeyWait, Alt
        KeyWait, Ctrl
        KeyWait, Shift
        Clipboard := ""
        SendInput, ^c
        ClipWait, 1
        if ErrorLevel {
            ShowOSD("请先选中需要填入的多行")
            return
        }
        picked := Clipboard
        count := StrSplit(StrReplace(picked, "`r`n", "`n"), "`n").Length()
        if (SubStr(picked, 0) = "`n")
            count--
        if (count < 1 || !InStr(picked, "`n")) {
            ShowOSD("请先选中需要填入的多行")
            return
        }
        ; Preserve the exact selection. Never move the caret to reconstruct full lines.
        source := picked
        IniRead, CFTab, %IniFile%, ColumnFill, TabSize, 4
        folder := A_Temp . "\Kedit-ColumnFill-" . DllCall("GetCurrentProcessId") . "-" . A_TickCount
        FileCreateDir, %folder%
        FileOpen(folder . "\source.txt", "w", "UTF-8-RAW").Write(source)
        FileOpen(folder . "\tab.txt", "w", "UTF-8-RAW").Write(CFTab)
        helper := A_ScriptDir . "\Kedit.Console\bin\Release\Kedit.Console.exe"
        if (A_IsCompiled) {
            ; A private executable per host instance avoids stale/locked tray binaries.
            helperDir := A_Temp . "\Kedit-ColumnEditor-" . DllCall("GetCurrentProcessId")
            FileCreateDir, %helperDir%
            helper := helperDir . "\Kedit.Console.exe"
            if !ColumnEditorExtracted {
                FileInstall, Kedit.Console\bin\Release\Kedit.Console.exe, %helper%, 1
                if ErrorLevel
                    throw Exception("无法释放列编辑器程序")
                ColumnEditorExtracted := true
            }
        }
        if !FileExist(helper)
            throw Exception("请先构建新版中控程序")
        Clipboard := saved
        FileOpen(folder . "\live", "w").Close()
        Run, "%helper%" --column-fill "%folder%",, UseErrorLevel, editorPid
        if (ErrorLevel = "ERROR")
            throw Exception("无法打开列编辑窗口")
        Loop {
            Process, Exist, %editorPid%
            if !ErrorLevel
                break
            if !FileExist(folder . "\accepted") {
                Sleep, 100
                continue
            }
            FileDelete, % folder . "\accepted"
            try {
                result := FileOpen(folder . "\result.txt", "r", "UTF-8").Read()
                if !WinExist("ahk_id " . owner)
                    throw Exception("原 Kedit 窗口已关闭；编辑内容已保留")
                WinActivate, ahk_id %owner%
                WinWaitActive, ahk_id %owner%,, 3
                if ErrorLevel
                    throw Exception("无法返回原 Kedit 窗口")
                Clipboard := ""
                SendInput, ^c
                ClipWait, 5
                if (ErrorLevel || !(Clipboard == source))
                    throw Exception("原选区已改变或无法读取，未写回；请恢复原选区后重试")
                if !WinActive("ahk_id " . owner)
                    throw Exception("焦点已改变，未写回")
                if (result = "") {
                    SendInput, {Delete}
                } else {
                    Clipboard := result
                    ClipWait, 5
                    if ErrorLevel
                        throw Exception("剪贴板尚未就绪，未写回")
                    SendInput, ^v
                }
                ; Keep clipboard intact until the user verifies the destination.
                FileOpen(folder . "\reply.tmp", "w", "UTF-8-RAW").Write("SENT")
            } catch writeError {
                FileOpen(folder . "\reply.tmp", "w", "UTF-8-RAW").Write(writeError.Message)
            }
            FileMove, % folder . "\reply.tmp", % folder . "\reply.txt", 1
        }
    } finally {
        if (folder != "" && InStr(folder, A_Temp . "\Kedit-ColumnFill-") = 1)
            FileRemoveDir, %folder%, 1
        Clipboard := saved
        saved := ""
    }
}

; =======================================================
; 多行注释 / 取消注释 (单键 Toggle 智能模式 - 完美时序版)
; =======================================================

; 1. 快捷键触发入口 (带互斥状态锁)
Label_ToggleComment:
    if (IsToggleBusy) {
        ShowOSD("⏳ 正在处理中，请稍候...")
        return
    }

    IsToggleBusy := true
    UsageToken_ToggleComment := UsageHit("ToggleComment")

    ; ★ 架构级防御：使用异步定时器剥离“热键生命周期”
    SetTimer, ProcessCommentToggle, -1
return

; 2. 实际干活的处理车间
ProcessCommentToggle:
    ; ★ 终极防粘滞：左右键精准点名释放 (剿灭 RCtrl 幽灵)
    SendInput, {Blind}{LCtrl Up}{RCtrl Up}{LAlt Up}{RAlt Up}{LShift Up}{RShift Up}

    ClipSaved := ClipboardAll
    Clipboard := ""

    BlockInput, On
    SendInput, ^c
    BlockInput, Off

    ; ★ 补丁 1
    SendInput, {Blind}{LCtrl Up}{RCtrl Up}{LAlt Up}{RAlt Up}{LShift Up}{RShift Up}

    ClipWait, 6.0
    if (ErrorLevel) {
        ShowOSD("Error: Copy Timeout")
        Clipboard := ClipSaved
        IsToggleBusy := false

        ; ★ 补丁 2
        SendInput, {Blind}{LCtrl Up}{RCtrl Up}{LAlt Up}{RAlt Up}{LShift Up}{RShift Up}
        SendInput, {LCtrl}
        return
    }

    FullText := Clipboard

    ; 【防堆叠机制：智能单行判定】
    StrReplace(FullText, "`n", "`n", LFCount)
    if (LFCount == 0 || (LFCount == 1 && RegExMatch(FullText, "\n$"))) {
        BlockInput, On
        SendInput, {Home}{Home}+{End}
        Sleep, 50
        Clipboard := ""
        SendInput, ^c
        BlockInput, Off

        ; ★ 补丁 3
        SendInput, {Blind}{LCtrl Up}{RCtrl Up}{LAlt Up}{RAlt Up}{LShift Up}{RShift Up}

        ClipWait, 1.0
        if (!ErrorLevel) {
            FullText := Clipboard
        } else {
            FullText := ""
        }
    }

    ; =======================================================
    ; 【核心修复：纯空行与 AHK 数组特性处理】
    ; =======================================================
    if (FullText == "`r`n" || FullText == "`n" || FullText == "") {
        TailStr := ""
        ProcessText := ""
    } else {
        RegExMatch(FullText, "(\r?\n)$", TailStr)
        ProcessText := RegExReplace(FullText, "(\r?\n)$", "")
    }

    Lines := StrSplit(ProcessText, "`n", "`r")
    LineCount := Lines.MaxIndex()
    if (LineCount == "")
        LineCount := 0

    if (LineCount == 0) {
        LineCount := 1
        Lines[1] := ""
    }

    Global CurrentProcessLines := LineCount

    ; 【状态判定】
    IsAllCommented := true
    for index, CurrentLine in Lines
    {
        if (CurrentLine == "" || !RegExMatch(CurrentLine, "^//")) {
            IsAllCommented := false
            Break
        }
    }

    ; 【自适应 OSD 反馈】
    ActionStr := IsAllCommented ? "Uncomment All" : "Comment All"
    if (LineCount > 1000) {
        ShowOSD(ActionStr . "  ⏳ 写入编辑器...", 0)
    } else {
        ShowOSD(ActionStr)
    }

    ; 【文本处理】
    NewText := ""
    for index, CurrentLine in Lines
    {
        if (IsAllCommented) {
            ProcessedLine := RegExReplace(CurrentLine, "^//", "")
        } else {
            ProcessedLine := "//" . CurrentLine
        }

        if (index > 1)
            NewText .= "`r`n" . ProcessedLine
        else
            NewText .= ProcessedLine
    }
    NewText .= TailStr

    ; =======================================================
    ; 【全新进化：安全粘贴与空内容清除】
    ; =======================================================
    if (NewText == "") {
        BlockInput, On
        SendInput, {Del}
        BlockInput, Off

        ; ★ 补丁 4
        SendInput, {Blind}{LCtrl Up}{RCtrl Up}{LAlt Up}{RAlt Up}{LShift Up}{RShift Up}
        SendInput, {LCtrl}

        PasteDelay := 100
    } else {
        Clipboard := NewText
        Sleep, 50

        BlockInput, On
        SendInput, ^v
        Sleep, 150
        BlockInput, Off

        ; ★ 补丁 5
        SendInput, {Blind}{LCtrl Up}{RCtrl Up}{LAlt Up}{RAlt Up}{LShift Up}{RShift Up}
        SendInput, {LCtrl}

        TotalChars := StrLen(NewText)
        PasteDelay := 100 + (TotalChars // 1000) * 5
        MaxPasteDelay := 1000

        if (LineCount > 50000) {
            MaxPasteDelay := 4000
        } else if (LineCount > 40000) {
            MaxPasteDelay := 3000
        } else if (LineCount > 30000) {
            MaxPasteDelay := 2000
        }

        if (PasteDelay > MaxPasteDelay) {
            PasteDelay := MaxPasteDelay
        }
    }

    SetTimer, RestoreClipboardBg, -%PasteDelay%
return

; =======================================================
; 后台恢复车间 (带指纹校验与最终反馈)
; =======================================================
RestoreClipboardBg:
    if (Clipboard == NewText) {
        Clipboard := ClipSaved
    }

    IsToggleBusy := false

    if (CurrentProcessLines > 1000) {
        ShowOSD("✔ Done!")
    }
return

; =======================================================
; Visual Studio 专用逻辑
; =======================================================
Label_VS_DefinitionAction:
    ; 中键默认需要支持“鼠标指向后台 VS 窗口”的场景。
    ; 先判断鼠标下方的窗口，避免在其他窗口中吞掉原生中键。
    MouseGetPos,,, VS_MouseHwnd
    WinGet, VS_MouseProcess, ProcessName, ahk_id %VS_MouseHwnd%
    if (VS_MouseProcess != "devenv.exe") {
        ; 该标签在全局中键模式下运行时，非 VS 窗口恢复原生中键。
        if (Key_VS_Peek = "MButton")
            SendInput {MButton}
        return
    }

    ; 中键模式下只接管代码文本编辑区；标签页等区域保留 VS 原生中键行为。
    ; A_Cursor 在 VS 编辑器中为 IBeam，在文档标签页通常为 Arrow。
    ; 这里先把非 IBeam 区域的中键原样交还给 VS，保留“中键关闭标签页”等原生行为。
    if (Key_VS_Peek = "MButton" && !VS_IsCodeEditorAtMouse()) {
        SendInput {MButton}
        return
    }

    ; 如果 VS 尚未激活，先激活鼠标指向的 VS 实例，再进行一次定位点击。
    VS_RootHwnd := DllCall("GetAncestor", "Ptr", VS_MouseHwnd, "UInt", 2, "Ptr")
    if (!WinActive("ahk_exe devenv.exe")) {
        WinActivate, ahk_id %VS_RootHwnd%
        WinWaitActive, ahk_id %VS_RootHwnd%,, 0.2
        if (ErrorLevel)
            return
    }

    UsageHit("VS_Peek")
    ShowOSD(VSDefinitionAction = "GoTo" ? "VS: Go To Definition" : "VS: Peek Definition")
    ; 1. 先发送左键点击，将光标定位到鼠标指向的单词上
    SendInput {LButton}

    ; 2. 稍微等待一下，确保 VS 有时间把光标移过去
    ; Sleep, 2

    ; 3. 按设置执行跳转定义或预览定义
    if (VSDefinitionAction = "GoTo")
        SendInput {F12}
    else
        SendInput !{F12}
return

; 判断中键是否落在 VS 的代码编辑区。
; 目前使用鼠标指针形状作为区域判断：这是 AHK 在不依赖 VS 扩展/API
; 的情况下最稳定、兼容性最好的方式。标签页、工具栏和滚动条不会是 IBeam。
VS_IsCodeEditorAtMouse() {
    return (A_Cursor = "IBeam")
}

Label_VS_NavigateBack:
    UsageHit("VS_Back")
    ShowOSD("VS: Navigate Back")
    ; 发送 Ctrl + -(减号)
    SendInput ^-
return

Label_VS_SendCtrlB:
    UsageHit("VS_Build")
    ShowOSD("VS: Send Ctrl+B")
    ; 发送 Ctrl + B (触发 VS 原生的生成或其他功能)
    SendInput ^b
return

Label_VS_BookmarkToggle:
    UsageHit("VS_BookmarkToggle")
    ShowOSD("VS: Toggle Bookmark")
    SendInput ^k
    Sleep, 50
    SendInput ^k
return

Label_VS_BookmarkNext:
    UsageHit("VS_BookmarkNext")
    ShowOSD("VS: Next Bookmark")
    SendInput ^k
    Sleep, 50
    SendInput ^n
return

Label_VS_BookmarkPrevious:
    UsageHit("VS_BookmarkPrevious")
    ShowOSD("VS: Previous Bookmark")
    SendInput ^k
    Sleep, 50
    SendInput ^p
return

Label_VS_BookmarkClear:
    UsageHit("VS_BookmarkClear")
    ShowOSD("VS: Clear Bookmarks")
    SendInput ^k
    Sleep, 50
    SendInput ^l
return

Label_VS_Redo:
    UsageHit("VS_Redo")
    ShowOSD("VS: Redo")
    SendInput ^+z
return

Label_VS_ToggleComment:
    if (VSCommentBusy)
        return
    VSCommentBusy := true
    ; 从 Ctrl+/ 热键线程退出，再等待右 Ctrl 的真实松开事件。
    SetTimer, ProcessVSCommentToggle, -1
return

ProcessVSCommentToggle:
    VSComment_HasClipboardBackup := false
    try {
        if (!VSCommentWaitCtrlRelease(1000)) {
            ShowOSD("请松开 Ctrl 后重试 VS 注释")
            return
        }
        if (!WinActive("ahk_exe devenv.exe"))
            return
        ; 清除可能遗留的模拟 Ctrl 状态，之后才发送 VS 组合键。
        SendInput, {Blind}{LCtrl Up}{RCtrl Up}
        UsageToken_VS_ToggleComment := UsageHit("VS_ToggleComment")
        VSComment_ClipSaved := ClipboardAll
        VSComment_HasClipboardBackup := true
        Clipboard := ""
        SendInput, ^c
        ClipWait, 0.5
        VSComment_SelectedText := ErrorLevel ? "" : Clipboard
        VSComment_Uncomment := VSSelectionNeedsUncomment(VSComment_SelectedText)
        if (VSComment_Uncomment) {
            ShowOSD("VS: Uncomment Selection")
            SendInput, ^k
            Sleep, 40
            SendInput, ^u
        } else {
            ShowOSD("VS: Comment Selection")
            SendInput, ^k
            Sleep, 40
            SendInput, ^c
        }
    } catch VSCommentError {
        ShowOSD("VS 注释未完成，请重试")
    } finally {
        try {
            if (VSComment_HasClipboardBackup)
                Clipboard := VSComment_ClipSaved
        } catch VSClipboardError {
        }
        VSComment_ClipSaved := ""
        try {
            if (!GetKeyState("LCtrl", "P") && !GetKeyState("RCtrl", "P"))
                SendInput, {Blind}{LCtrl Up}{RCtrl Up}
        } catch VSKeyError {
        }
        VSCommentBusy := false
    }
return

VSCommentWaitCtrlRelease(TimeoutMs) {
    Started := A_TickCount
    while (GetKeyState("LCtrl", "P") || GetKeyState("RCtrl", "P")) {
        if (A_TickCount - Started >= TimeoutMs)
            return false
        Sleep, 10
    }
    return true
}

VSSelectionNeedsUncomment(Text) {
    ; VS 注释后，第一行的 // 可能位于原选区左侧；第二行通常仍能带出 //。
    ; 按前两行判断，避免移动选区，也只认 //，不处理块注释。
    Lines := StrSplit(Text, "`n", "`r")
    FirstLine := (Lines.MaxIndex() >= 1) ? LTrim(Lines[1], " `t") : ""
    SecondLine := (Lines.MaxIndex() >= 2) ? LTrim(Lines[2], " `t") : ""

    FirstHasComment := RegExMatch(FirstLine, "^//")
    SecondHasComment := RegExMatch(SecondLine, "^//")
    return (FirstHasComment || SecondHasComment)
}

ProcessKeditWindow(winTitle, delay)
{
    ; 【优化建议】
    ; 原代码使用 IfWinExist, Kedit，这很危险。
    ; 如果 Kedit 只是"存在"在后台，但当前激活的是 Chrome，
    ; SendInput {Enter} 会把回车键发送给 Chrome。
    ; 建议改为 IfWinActive (只有当 Kedit 是激活窗口时才发回车)
    ; 或者保持原样（如果您确信 Kedit 此时一定是激活的）

    IfWinActive, Kedit  ; <--- 建议修改此处，确保只有 Kedit 在前台时才发 Enter
    {
        WinGetText, winText, Kedit
        if !(InStr(winText, "This file has been modified outside of Kedit"))
        {
            SendInput {Enter}
        }
        else
        {
            return
        }
    }
    else
    {
        return
    }
}

UpdateHotkeys() {
    global
    RefreshKeditMenus()
    SetLocateContext()
    SetCompatibleHotkey(Key_ClipboardLocate, "Label_ClipboardLocate", HotkeysSuspended ? "Off" : "On")
    Hotkey, IfWinActive
    HotkeyState := HotkeysSuspended ? "Off" : "On"
    ; --- [新增代码] 第一组：全局快捷键 ---
    Hotkey, IfWinActive
    Hotkey, Pause, Label_UsagePause, On
    try {
        ; 注册 Ctrl+Q (快速打开目录)
        SetCompatibleHotkey(Key_CtrlQ, "Label_CtrlQ", HotkeyState)
    } catch e {
        StartupHotkeysOK := false
        MsgBox, 16, 错误, 无法注册全局快捷键 (%Key_CtrlQ%)
    }

    ; --- [新增代码] 第二组：Kedit 专用快捷键 ---
    Hotkey, IfWinActive, ahk_exe kedit.exe
    try {
        SetCompatibleHotkey(Key_GoToDef, "Label_GoToDef", HotkeyState)
        SetCompatibleHotkey(Key_ShiftF2, "Label_ShiftF2", HotkeyState)
        SetCompatibleHotkey(Key_AltF, "Label_AltF", HotkeyState)
        SetCompatibleHotkey(Key_CtrlW, "Label_CtrlW", HotkeyState)
        SetCompatibleHotkey(Key_AltA, "Label_AltA", HotkeyState)
        SetCompatibleHotkey(Key_ColumnInsert, "Label_ColumnInsert", HotkeyState)
        SetCompatibleHotkey(Key_SmartClick, "Label_SmartClick", HotkeyState)
        SetCompatibleHotkey(Key_ToggleComment, "Label_ToggleComment", HotkeyState)
        SetCompatibleHotkey(Key_SpacesToTabs, "Label_SpacesToTabs", HotkeyState)
        SetCompatibleHotkey(Key_InsertFlowNode, "Label_InsertFlowNode", HotkeyState)
        FlowInsertTrace("registered key=" . Key_InsertFlowNode . "; state=" . HotkeyState)
        SetCompatibleHotkey(Key_RenumberBins, "Label_RenumberBins", HotkeyState)
        SetCompatibleHotkey(Key_FindClipboard, "Label_FindClipboard", HotkeyState)
    } catch e {
        StartupHotkeysOK := false
        MsgBox, 16, 错误, 加载快捷键失败。
    }

    ; --- [新增代码] 第三组：资源管理器专用快捷键 ---
    Hotkey, IfWinActive, ahk_class CabinetWClass
    try {
        SetCompatibleHotkey(Key_RunPy, "Label_RunPy", HotkeyState)
    } catch e {
        StartupHotkeysOK := false
        MsgBox, 16, 错误, 无法注册资源管理器运行 Python 快捷键 (%Key_RunPy%)
    }
    try {
        SetCompatibleHotkey(Key_SafeRobocopy, "Label_SafeRobocopy", HotkeyState)
        LogSafeRobocopyDiagnostic("register", "key=" . Key_SafeRobocopy . "; state=" . HotkeyState . "; context=CabinetWClass")
    } catch e {
        StartupHotkeysOK := false
        LogSafeRobocopyDiagnostic("register-failed", "key=" . Key_SafeRobocopy . "; " . e.Message)
        MsgBox, 16, 错误, % "无法注册安全批量复制快捷键 (" . Key_SafeRobocopy . ")：" . e.Message
    }

    ; [新增代码] Visual Studio 专用区域 (devenv.exe)
    ; 默认中键需要全局监听，才能在 VS 未激活时根据鼠标下方窗口接管一次点击。
    Hotkey, IfWinActive
    Hotkey, $MButton, Label_VS_DefinitionAction, Off
    Hotkey, IfWinActive, ahk_exe devenv.exe
    Hotkey, MButton, Label_VS_DefinitionAction, Off
    try {
        ; [修改] 使用变量 Key_VS_Peek
        if (Key_VS_Peek = "MButton") {
            Hotkey, IfWinActive
            Hotkey, $MButton, Label_VS_DefinitionAction, %HotkeyState%
        } else {
            Hotkey, IfWinActive, ahk_exe devenv.exe
            SetCompatibleHotkey(Key_VS_Peek, "Label_VS_DefinitionAction", HotkeyState)
        }

        ; [修改] 使用变量 Key_VS_Back
        Hotkey, IfWinActive, ahk_exe devenv.exe
        SetCompatibleHotkey(Key_VS_Back, "Label_VS_NavigateBack", HotkeyState)

        ; [修改] 使用变量 Key_VS_Build
        SetCompatibleHotkey(Key_VS_Build, "Label_VS_SendCtrlB", HotkeyState)
        SetCompatibleHotkey(Key_VS_ToggleComment, "Label_VS_ToggleComment", HotkeyState)
        SetCompatibleHotkey(Key_VS_BookmarkToggle, "Label_VS_BookmarkToggle", HotkeyState)
        SetCompatibleHotkey(Key_VS_BookmarkNext, "Label_VS_BookmarkNext", HotkeyState)
        SetCompatibleHotkey(Key_VS_BookmarkPrevious, "Label_VS_BookmarkPrevious", HotkeyState)
        SetCompatibleHotkey(Key_VS_BookmarkClear, "Label_VS_BookmarkClear", HotkeyState)
        SetCompatibleHotkey(Key_VS_Redo, "Label_VS_Redo", HotkeyState)
    } catch e {
        StartupHotkeysOK := false
        MsgBox, 16, 错误, 无法注册 Visual Studio 快捷键。
    }
}

ToggleManagedHotkeys:
    HotkeysSuspended := !HotkeysSuspended
    UpdateHotkeys()
    if (HotkeysSuspended) {
        Menu, Tray, Check, Pause：屏蔽/恢复快捷键
        ShowOSD("快捷键已屏蔽", 1200, "noCompanion")
    } else {
        Menu, Tray, Uncheck, Pause：屏蔽/恢复快捷键
        ShowOSD("快捷键已恢复", 1200, "noCompanion")
    }
return

; [新增代码] =======================================================
; Ctrl+Q 快速打开逻辑 (支持文件和文件夹)
; =======================================================
Label_CtrlQ:
    UsageHit("CtrlQ")
    ; 1. 获取路径属性，检查是否存在
    PathAttr := FileExist(Path_QuickOpen)

    if (!PathAttr) {
        ShowOSD("路径不存在!")
        MsgBox, 48, 错误, 目标路径或文件不存在: `n%Path_QuickOpen%`n`n请在托盘菜单中 [设置: 修改打开的路径] 进行重新配置。
        return
    }

    ; 2. 显示 OSD
    ShowOSD("Open: " . Path_QuickOpen)

    ; 3. 根据属性判断是文件夹还是文件
    if InStr(PathAttr, "D") {
        ; 如果属性包含 "D"，说明是文件夹，使用 explore 打开资源管理器
        Run, explore %Path_QuickOpen%
    } else {
        ; 否则是文件，直接 Run 会调用系统默认关联程序打开该文件
        Run, %Path_QuickOpen%
    }
return

; =======================================================
; 设置界面逻辑
; =======================================================
SetKey_GoToDef:
    ConsoleKeditPage := 2
    Gosub, OpenConsoleRoute
return

SetKey_ShiftF2:
    ConsoleKeditPage := 3
    Gosub, OpenConsoleRoute
return

SetKey_AltF:
    ConsoleKeditPage := 4
    Gosub, OpenConsoleRoute
return

SetKey_CtrlW:
    ConsoleKeditPage := 5
    Gosub, OpenConsoleRoute
return

SetKey_AltA:
    ConsoleKeditPage := 6
    Gosub, OpenConsoleRoute
return

SetKey_ColumnInsert:
    ConsoleKeditPage := 7
    Gosub, OpenConsoleRoute
return

SetKey_SmartClick:
    ConsoleKeditPage := 10
    Gosub, OpenConsoleRoute
return

SetKey_RunPy:
    ChangeHotkey("RunPy", "在资源管理器中直接运行选中脚本`n(仅对 .py 文件生效)", Key_RunPy)
return

SetKey_SafeRobocopy:
    ConsoleKeditPage := 303
    Gosub, OpenConsoleRoute
return

SetKey_ToggleComment:
    ConsoleKeditPage := 8
    Gosub, OpenConsoleRoute
return

SetKey_SpacesToTabs:
    ConsoleKeditPage := 9
    Gosub, OpenConsoleRoute
return

SetKey_ClipboardLocate:
    ConsoleKeditPage := 13
    Gosub, OpenConsoleRoute
return

SetKey_InsertFlowNode:
    ConsoleKeditPage := 12
    Gosub, OpenConsoleRoute
return

SetKey_RenumberBins:
    ConsoleKeditPage := 11
    Gosub, OpenConsoleRoute
return

SetKey_FindClipboard:
    ConsoleKeditPage := 1
    Gosub, OpenConsoleRoute
return

SetQuickOpen_All:
    ; 调用新的二合一设置函数
    ; 参数: (当前快捷键, 当前路径)
    ChangeQuickOpenSettings(Key_CtrlQ, Path_QuickOpen)
return

; =======================================================
; Visual Studio 快捷键设置入口
; =======================================================
SetKey_VS_Peek:
    ConsoleKeditPage := 101
    Gosub, OpenConsoleRoute
return

SetKey_VS_Back:
    ConsoleKeditPage := 102
    Gosub, OpenConsoleRoute
return

SetKey_VS_Build:
    ConsoleKeditPage := 103
    Gosub, OpenConsoleRoute
return

SetKey_VS_ToggleComment:
    ConsoleKeditPage := 104
    Gosub, OpenConsoleRoute
return

SetKey_VS_BookmarkToggle:
    ConsoleKeditPage := 105
    Gosub, OpenConsoleRoute
return

SetKey_VS_BookmarkNext:
    ConsoleKeditPage := 106
    Gosub, OpenConsoleRoute
return

SetKey_VS_BookmarkPrevious:
    ConsoleKeditPage := 107
    Gosub, OpenConsoleRoute
return

SetKey_VS_BookmarkClear:
    ConsoleKeditPage := 109
    Gosub, OpenConsoleRoute
return

SetKey_VS_Redo:
    ConsoleKeditPage := 108
    Gosub, OpenConsoleRoute
return

; =======================================================
; ★★★ 核心辅助：强制获取 Temp 路径 ★★★
; =======================================================
GetTempPath(FileName) {
    MediaDir := A_Temp . "\Kedit_Media"
    if (!FileExist(MediaDir))
        FileCreateDir, %MediaDir%

    TargetPath := MediaDir . "\" . FileName

    ; --- 混合更新逻辑 ---
    ; 1. 经常变动的小文件：强制覆盖 (Flag 设为 1)，确保换图后立即生效
    if (FileName = "logo.png") {
        FileInstall, logo.png, %TargetPath%, 1
    }
    else if (FileName = "btn_yellow.png") {
        FileInstall, btn_yellow.png, %TargetPath%, 1
    }
    else if (FileName = "Kedit.Console.exe") {
        FileInstall, Kedit.Console\bin\Release\Kedit.Console.exe, %TargetPath%, 1
    }
    else if (FileName = "companion_success.png") {
        FileInstall, osd_assets\companion_success.png, %TargetPath%, 1
    }
    else if (FileName = "companion_question.png") {
        FileInstall, osd_assets\companion_question.png, %TargetPath%, 1
    }
    else if (FileName = "companion_busy.png") {
        FileInstall, osd_assets\companion_busy.png, %TargetPath%, 1
    }
    else if (FileName = "MSTSC_Monitor.exe") {
        FileInstall, MSTSC_Monitor.exe, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_00.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_00.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_01.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_01.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_02.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_02.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_03.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_03.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_04.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_04.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_05.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_05.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_06.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_06.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_07.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_07.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_08.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_08.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_09.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_09.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_10.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_10.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_11.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_11.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_12.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_12.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_13.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_13.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_14.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_14.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_15.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_15.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_16.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_16.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_17.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_17.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_18.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_18.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_19.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_19.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_20.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_20.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_21.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_21.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_22.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_22.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_23.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_23.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_24.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_24.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_25.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_25.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_26.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_26.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_27.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_27.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_28.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_28.png, %TargetPath%, 1
    }
    else if (FileName = "atri_cat_29.png") {
        FileInstall, osd_assets\atri_cat_frames\atri_cat_29.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_00.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_00.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_01.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_01.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_02.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_02.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_03.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_03.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_04.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_04.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_05.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_05.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_06.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_06.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_07.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_07.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_08.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_08.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_09.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_09.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_10.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_10.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_11.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_11.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_12.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_12.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_13.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_13.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_14.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_14.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_15.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_15.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_16.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_16.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_17.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_17.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_18.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_18.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_19.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_19.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_20.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_20.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_21.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_21.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_22.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_22.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_23.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_23.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_24.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_24.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_25.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_25.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_26.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_26.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_27.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_27.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_28.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_28.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_29.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_29.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_30.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_30.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_31.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_31.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_32.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_32.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_33.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_33.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_34.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_34.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_35.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_35.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat2_36.png") {
        FileInstall, osd_assets\atri_cat_frames2\my_cat_36.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_00.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_00.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_01.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_01.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_02.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_02.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_03.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_03.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_04.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_04.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_05.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_05.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_06.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_06.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_07.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_07.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_08.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_08.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_09.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_09.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_10.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_10.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_11.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_11.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_12.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_12.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_13.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_13.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_14.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_14.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_15.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_15.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_16.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_16.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_17.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_17.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_18.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_18.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_19.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_19.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_20.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_20.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_21.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_21.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_22.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_22.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_23.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_23.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_24.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_24.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_25.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_25.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_26.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_26.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_27.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_27.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_28.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_28.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_29.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_29.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_30.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_30.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_31.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_31.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_32.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_32.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_33.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_33.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_34.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_34.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_35.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_35.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_36.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_36.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_37.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_37.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_38.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_38.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_39.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_39.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_40.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_40.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_41.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_41.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_42.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_42.png, %TargetPath%, 1
    }
    else if (FileName = "my_cat3_43.png") {
        FileInstall, osd_assets\atri_cat_frames3\my_cat_43.png, %TargetPath%, 1
    }

    ; 2. 庞大的静态资源：仅在不存在时释放，节省启动时间
    else {
        if (!FileExist(TargetPath)) {
            if (FileName = "mpv.exe")
                FileInstall, mpv.exe, %TargetPath%, 1
            else if (FileName = "side.mp4")
                FileInstall, side.mp4, %TargetPath%, 1
        }
    }
    return TargetPath
}

PlayMpvInGui(Hwnd, VideoPath) {
    Global MPV_PIDs

    MpvPath := GetTempPath("mpv.exe")
    if (!FileExist(MpvPath))
        return 0

    HwndDec := Hwnd + 0

    Args := " --wid=" . HwndDec
    Args .= " --no-config"
    Args .= " --terminal=no"
    Args .= " --loop=inf"
    Args .= " --no-border"
    Args .= " --autofit=100%x100%"
    Args .= " --panscan=1.0"
    Args .= " --no-input-default-bindings"
    Args .= " --no-osc"
    Args .= " --mute=yes"
    Args .= " --keep-open=yes"
    Args .= " --vo=gpu"
    Args .= " --hwdec=auto"
    Args .= " --force-window=immediate"
    Args .= " --demuxer-readahead-secs=0"  ; 禁用预读缓冲，加快首帧出现
    Args .= " --cache=no"                  ; 禁用文件缓存，进一步降低首帧延迟

    Cmd := """" . MpvPath . """" . Args . " """ . VideoPath . """"

    Run, %Cmd%, , Hide, ThisPID
    MPV_PIDs[ThisPID] := 1
    return ThisPID
}

; =======================================================
; 通用修改函数
; =======================================================
ChangeHotkey(KeyName, DisplayText, CurrentKey, CurrentAction := "") {
    global
    Gui, Destroy
    Gui, -MinimizeBox

    Gui, -Caption +Border +HwndhSettingsGui
    Gui, Color, White

    SideW := 760
    IsVSDefinition := (KeyName = "VS_Peek")
    SideH := IsVSDefinition ? 500 : 430

    SidebarPath := GetTempPath("side.mp4")
    XStart := 20

    if (FileExist(SidebarPath)) {
        Gui, Add, Text, x0 y0 w%SideW% h%SideH% HwndhVideoContainer
        XStart := SideW + 20
    }

    Gui, Add, Text, x%XStart% y40, %DisplayText%

    Gui, Add, Text, x%XStart% y+10, 当前设置:
    Gui, Font, Bold
    Gui, Add, Text, x+5 yp cBlue, %CurrentKey%
    Gui, Font
    Gui, Add, Text, x%XStart% y+10 h2 w300 0x10

    if (IsVSDefinition) {
        Gui, Font, Bold cBlue
        Gui, Add, Text, x%XStart% y+15 h20, 2. 定义动作
        Gui, Font, Norm cDefault
        Gui, Add, Radio, vVSDefinitionChoice x%XStart% y+8, 跳转到定义 (F12)
        Gui, Add, Radio, x%XStart% y+5, 预览定义 (Alt+F12)
        if (CurrentAction = "Peek")
            GuiControl,, VSDefinitionChoice, 2
        else
            GuiControl,, VSDefinitionChoice, 1
    }

    Gui, Add, Text, x%XStart% y+10, 方法A - 键盘录入 (不支持鼠标键):
    Gui, Add, Hotkey, vNewHotkey Limit1 x%XStart% y+5, %CurrentKey%
    Gui, Add, Text, x%XStart% y+15, 方法B - 手动输入代码 (鼠标/组合键):
    Gui, Add, CheckBox, vManualMode gToggleInput x%XStart% y+2=5 h25, 启用手动输入
    Gui, Add, Edit, vManualInput Disabled w200 x%XStart% y+5, %CurrentKey%
    Gui, Add, GroupBox, x%XStart% y+15 w280 h110, 鼠标按键代码速查 (复制填入下方)
    Gui, Add, Text, xp+10 yp+20, 左键: LButton`t`t右键: RButton
    Gui, Add, Text, y+5, 中键: MButton`t`t侧键后: XButton1
    Gui, Add, Text, y+5, 侧键前: XButton2`t滚轮: WheelUp/Down
    Gui, Add, Text, y+10 cRed, 组合键符号:  Ctrl(^), Alt(!), Shift(+)

    BtnStartX := XStart + 35
    Gui, Add, Button, default gSaveHotkey h30 w100 x%BtnStartX% y+40, 保存修改
    Gui, Add, Button, gCancelHotkey h30 w100 x+10, 取消修改

    Gui, Show, h%SideH%, 修改快捷键 - %KeyName%

    if (FileExist(SidebarPath)) {
        PlayMpvInGui(hVideoContainer, SidebarPath)
    }

    OnMessage(0x201, "WM_LBUTTONDOWN")

    CurrentEditingKey := KeyName
    return

    ToggleInput:
    Gui, Submit, NoHide
    if (ManualMode) {
        GuiControl, Disable, NewHotkey
        GuiControl, Enable, ManualInput
        GuiControl, Focus, ManualInput
    } else {
        GuiControl, Enable, NewHotkey
        GuiControl, Disable, ManualInput
        GuiControl, Focus, NewHotkey
    }
    return

    SaveHotkey:
    Gui, Submit
    Gosub, KillAllMpv
    FinalKey := (ManualMode) ? ManualInput : NewHotkey
    if (FinalKey = "") {
        MsgBox, 48, 提示, 快捷键不能为空。
        return
    }
    OldKey := Key_%CurrentEditingKey%
    HotkeyContext := (InStr(CurrentEditingKey, "VS_") = 1) ? "ahk_exe devenv.exe" : "ahk_exe kedit.exe"
    Hotkey, IfWinActive, %HotkeyContext%
    try {
        Hotkey, %OldKey%, Off
    }
    Key_%CurrentEditingKey% := FinalKey
    IniWrite, %FinalKey%, %IniFile%, Hotkeys, %CurrentEditingKey%
    if (CurrentEditingKey = "VS_Peek") {
        VSDefinitionAction := (VSDefinitionChoice = 2) ? "Peek" : "GoTo"
        IniWrite, %VSDefinitionAction%, %IniFile%, Settings, VSDefinitionAction
    }
    UpdateHotkeys()
    Gui, Destroy
    MsgBox, 64, 成功, %KeyName% 已更新为: %FinalKey%
    return

    CancelHotkey:
    Gosub, KillAllMpv
    Gui, Destroy
    return
}

WM_LBUTTONDOWN() {
    PostMessage, 0xA1, 2
}

WM_MOVE(wParam, lParam, msg, hwnd) {
    Global hMainBg, hCard, OffsetX, OffsetY
    if (hwnd = hMainBg) {
        WinGetPos, mX, mY, , , ahk_id %hMainBg%
        NewX := mX + OffsetX
        NewY := mY + OffsetY
        WinMove, ahk_id %hCard%, , %NewX%, %NewY%
    }
}

; =======================================================
; 新增：通用的路径修改界面 (保持 UI 风格一致)
; =======================================================
; =======================================================
; 新增：快速打开功能的【二合一设置界面】
; =======================================================
ChangeQuickOpenSettings(CurrentKey, CurrentPath) {
    global
    Gui, Destroy
    Gui, -MinimizeBox
    Gui, -Caption +Border +HwndhSettingsGui
    Gui, Color, White

    ; --- 界面尺寸与背景 ---
    SideW := 760
    SideH := 450
    SidebarPath := GetTempPath("side.mp4")
    XStart := 20

    if (FileExist(SidebarPath)) {
        Gui, Add, Text, x0 y0 w%SideW% h%SideH% HwndhVideoContainer
        XStart := SideW + 20
    }

    ; --- 标题 ---
    Gui, Add, Text, x%XStart% y30, 快速打开 - 功能设置
    Gui, Add, Text, x%XStart% y+10 h2 w300 0x10 ; 分割线

    ; --- 区域 1: 快捷键设置 ---
    ; [修复点 1] 先设置字体为粗体+蓝色，再添加文本
    Gui, Font, Bold cBlue
    Gui, Add, Text, x%XStart% y+20 h20, 1. 触发快捷键
    ; [修复点 2] 恢复默认字体 (黑色, 正常粗细)
    Gui, Font, Norm cDefault

    Gui, Add, Text, x%XStart% y+10, 当前: %CurrentKey%
    Gui, Add, Text, x+20 yp, 新快捷键 (请直接按下):

    Gui, Add, Hotkey, vNewKeyInput x%XStart% y+5 w200 h25, %CurrentKey%

    Gui, Add, CheckBox, vUseManualKey gToggleManualKey x+10 yp+5, 手动输入代码
    Gui, Add, Edit, vNewKeyManual Disabled x%XStart% y+5 w200 h25 Hidden, %CurrentKey%

    ; --- 区域 2: 目标路径设置 ---
    ; [修复点 3] 同样的逻辑，先设粗体
    Gui, Font, Bold cBlue
    Gui, Add, Text, x%XStart% y+30 h20, 2. 目标文件夹路径
    ; [修复点 4] 恢复默认
    Gui, Font, Norm cDefault

    Gui, Add, Edit, vNewPathInput x%XStart% y+10 w240 h25, %CurrentPath%
    Gui, Add, Button, gBrowseFolderTarget x+10 yp w80 h25, 📂 浏览...

    ; --- 底部按钮 ---
    Gui, Add, Button, default gSaveQuickOpenSettings h35 w120 x%XStart% y+40, 保存全部修改
    Gui, Add, Button, gCancelQuickOpenSettings h35 w100 x+20, 取消

    Gui, Show, h%SideH%, 快速打开设置

    if (FileExist(SidebarPath)) {
        PlayMpvInGui(hVideoContainer, SidebarPath)
    }

    OnMessage(0x201, "WM_LBUTTONDOWN")
    return

    ; --- 内部交互逻辑 ---
    ToggleManualKey:
    Gui, Submit, NoHide
    if (UseManualKey) {
        GuiControl, Hide, NewKeyInput
        GuiControl, Show, NewKeyManual
        GuiControl, Enable, NewKeyManual
        GuiControl, Focus, NewKeyManual
    } else {
        GuiControl, Show, NewKeyInput
        GuiControl, Hide, NewKeyManual
        GuiControl, Disable, NewKeyManual
        GuiControl, Focus, NewKeyInput
    }
    return

    BrowseFolderTarget:
    Gui, Submit, NoHide
    FileSelectFolder, SelectedFolder, *%NewPathInput%, 3, 请选择目标文件夹
    if (SelectedFolder != "") {
        GuiControl,, NewPathInput, %SelectedFolder%
    }
    return

    SaveQuickOpenSettings:
    Gui, Submit
    Gosub, KillAllMpv

    ; 1. 获取最终的快捷键
    FinalKey := (UseManualKey) ? NewKeyManual : NewKeyInput
    if (FinalKey = "") {
        MsgBox, 48, 错误, 快捷键不能为空。
        return
    }

    ; 2. 获取最终路径
    FinalPath := NewPathInput
    if (FinalPath = "") {
        MsgBox, 48, 错误, 路径不能为空。
        return
    }

    ; 3. 简单的路径检查 (这里放宽了检查，只要不是空的就行，因为可能是网络路径)
    if (FinalPath = "") {
        MsgBox, 48, 警告, 路径无效。
        return
    }

    ; 4. 关闭旧快捷键
    Hotkey, IfWinActive
    try {
        SetCompatibleHotkey(Key_CtrlQ, "", "Off")
    }

    ; 5. 更新变量与 INI
    Key_CtrlQ := FinalKey
    Path_QuickOpen := FinalPath

    IniWrite, %Key_CtrlQ%, %IniFile%, Hotkeys, CtrlQ
    IniWrite, %Path_QuickOpen%, %IniFile%, Settings, QuickPath

    ; 6. 重新注册所有热键
    UpdateHotkeys()

    Gui, Destroy
    MsgBox, 64, 成功, 设置已更新！`n快捷键: %Key_CtrlQ%`n路径: %Path_QuickOpen%
    return

    CancelQuickOpenSettings:
    Gosub, KillAllMpv
    Gui, Destroy
    return
}

; =======================================================
; 自动更新逻辑模块
; =======================================================
LaunchMSTSCMonitor:
    ; 监控程序是独立软件：菜单只负责启动，不在 Kedit 退出时结束它。
    Process, Exist, MSTSC_Monitor.exe
    if (ErrorLevel) {
        ShowOSD("MSTSC 监控已在运行", 1200, "noCompanion")
        return
    }

    MonitorPath := GetTempPath("MSTSC_Monitor.exe")
    if (!FileExist(MonitorPath)) {
        MsgBox, 16, 启动失败, MSTSC_Monitor.exe 未能释放到临时目录。
        return
    }

    MonitorDir := A_Temp . "\Kedit_Media"
    Run, "%MonitorPath%", %MonitorDir%, UseErrorLevel, MonitorPID
    if (ErrorLevel) {
        MsgBox, 16, 启动失败, 无法启动 MSTSC_Monitor.exe。
        return
    }
    ShowOSD("MSTSC 监控已启动", 1200, "noCompanion")
return

ToggleAutoUpdateCheck:
    EnableAutoUpdateCheck := !EnableAutoUpdateCheck
    IniWrite, %EnableAutoUpdateCheck%, %IniFile%, Settings, EnableAutoUpdateCheck
    if (EnableAutoUpdateCheck) {
        Menu, Tray, Check, 自动检查更新
        SetTimer, AutoCheckForUpdateInitial, -30000
        SetTimer, AutoCheckForUpdate, 21600000
        ShowOSD("自动检查更新已开启", 1200, "noCompanion")
    } else {
        Menu, Tray, Uncheck, 自动检查更新
        SetTimer, AutoCheckForUpdateInitial, Off
        SetTimer, AutoCheckForUpdate, Off
        ShowOSD("自动检查更新已关闭", 1200, "noCompanion")
    }
return

LaunchKeditConsole:
    ConsoleKeditPage := 0
OpenConsoleRoute:
    ; Check the hidden console before extracting its EXE (which may still be running).
    ExistingConsole := DllCall("FindWindow", "Ptr", 0, "Str", "Kedit 中控", "Ptr")
    if (ExistingConsole) {
        DllCall("PostMessage", "Ptr", ExistingConsole, "UInt", 0x8002, "Ptr", A_ScriptHwnd, "Ptr", ConsoleKeditPage)
        ConsoleStateAttempts := 0
        SetTimer, SendConsoleState, 500
        return
    }
    if (A_IsCompiled)
        ConsolePath := GetTempPath("Kedit.Console.exe")
    else
        ConsolePath := A_ScriptDir . "\Kedit.Console\bin\Release\Kedit.Console.exe"
    if (!FileExist(ConsolePath)) {
        if (!ConsoleUpdateBackground)
            MsgBox, 48, Kedit 中控, 尚未找到 WPF 中控程序。`n请先构建:`n%ConsolePath%
        return
    }

    ConsoleVideoPath := GetTempPath("side.mp4")
    ConsoleHwnd := A_ScriptHwnd + 0
    ConsoleRouteArg := " --kedit-page " . ConsoleKeditPage
    if (ConsoleUpdateLaunch)
        ConsoleRouteArg .= " --check-updates" . (ConsoleUpdateBackground ? " --background-update" : "")
    Run, "%ConsolePath%" "%ConsoleVideoPath%" "%ConsoleHwnd%" --settings "%IniFile%"%ConsoleRouteArg%, , UseErrorLevel, KeditConsolePID
    if (ErrorLevel) {
        if (!ConsoleUpdateBackground)
            MsgBox, 16, Kedit 中控, 无法启动 WPF 中控程序。
        return
    }
    ConsoleStateAttempts := 0
    SetTimer, SendConsoleState, 500
return

SendConsoleState:
    ; Phase 2：通过本机命名管道向 WPF 中控发送只读状态请求。
    ConsoleStateAttempts++
    ConsoleScriptPath := StrReplace(A_ScriptFullPath, "\", "\\")
    ConsoleRequest := "{""id"":""ahk-start"",""command"":""get_state"",""protocol"":1,""current_version"":""" . CurrentVersion . """,""script_path"":""" . ConsoleScriptPath . """,""compiled"":" . (A_IsCompiled ? 1 : 0) . ",""auto_update"":" . EnableAutoUpdateCheck . ",""osd"":" . EnableOSD . ",""companion"":" . EnableCompanionOSD . ",""go_to_def"":""" . Key_GoToDef . """,""vs_bookmark_toggle"":""" . Key_VS_BookmarkToggle . """,""vs_bookmark_next"":""" . Key_VS_BookmarkNext . """,""vs_bookmark_previous"":""" . Key_VS_BookmarkPrevious . """,""vs_bookmark_clear"":""" . Key_VS_BookmarkClear . """,""vs_redo"":""" . Key_VS_Redo . """}`n"
    PipeHandle := DllCall("CreateFile", "Str", "\\.\pipe\Kedit.Console", "UInt", 0xC0000000
        , "UInt", 0, "Ptr", 0, "UInt", 3, "UInt", 0, "Ptr", 0, "Ptr")
    if (PipeHandle != -1 && PipeHandle != 0) {
        RequestBytes := StrPut(ConsoleRequest, "UTF-8")
        VarSetCapacity(RequestBuffer, RequestBytes, 0)
        StrPut(ConsoleRequest, &RequestBuffer, RequestBytes, "UTF-8")
        WriteOk := DllCall("WriteFile", "Ptr", PipeHandle, "Ptr", &RequestBuffer
            , "UInt", RequestBytes - 1, "UInt*", BytesWritten, "Ptr", 0)
        VarSetCapacity(ResponseBuffer, 1024, 0)
        DllCall("ReadFile", "Ptr", PipeHandle, "Ptr", &ResponseBuffer, "UInt", 1023
            , "UInt*", BytesRead, "Ptr", 0)
        DllCall("CloseHandle", "Ptr", PipeHandle)
        if (WriteOk && BytesWritten > 0) {
            SetTimer, SendConsoleState, Off
            ConsoleStateAttempts := 0
        } else {
            AppendConsolePipeLog("WriteFile failed, error=" . DllCall("GetLastError"))
        }
    } else {
        AppendConsolePipeLog("CreateFile failed, error=" . DllCall("GetLastError"))
    }
    if (ConsoleStateAttempts >= 20) {
        SetTimer, SendConsoleState, Off
        ConsoleStateAttempts := 0
    }
return

AppendConsolePipeLog(Message) {
    LogPath := A_Temp . "\Kedit_Media\ConsolePipe.log"
    FileAppend, %A_Now% %A_MSec% %Message%`n, %LogPath%
}


AddKeditMenu(Name, Caption) {
    global KeditMenuLabels, KeditMenuTitles
    if (!IsObject(KeditMenuLabels)) {
        KeditMenuLabels := {}
        KeditMenuTitles := {}
    }
    KeditMenuLabels[Name] := Caption
    KeditMenuTitles[Name] := Caption
    Label := "SetKey_" . Name
    Menu, Tray, Add, %Caption%, %Label%
}
RefreshKeditMenus() {
    global
    if (!IsObject(KeditMenuLabels))
        return
    Titles := {ClipboardLocate:"剪贴板定位文件", InsertFlowNode:"FLOW 插入测试节点", RenumberBins:"FLOW Bin 递增编号", FindClipboard:"查找剪贴板内容", GoToDef:"侧后键 / Ctrl+B", ShiftF2:"侧前键 / Shift+F2", AltF:"文件中查找", CtrlW:"关闭窗口", AltA:"另存为", ColumnInsert:"列填入数据", ToggleComment:"注释 / 取消注释", SpacesToTabs:"行首空格转 Tab", SmartClick:"智能点击 / 跳转定义", SafeRobocopy:"安全批量复制", VS_Peek:"VS 跳转 / 预览定义", VS_Back:"VS 回退", VS_Build:"VS 生成", VS_ToggleComment:"VS 注释 / 取消注释", VS_BookmarkToggle:"VS 建立 / 取消书签", VS_BookmarkNext:"VS 下一个书签", VS_BookmarkPrevious:"VS 上一个书签", VS_BookmarkClear:"VS 清除书签", VS_Redo:"VS 重做"}
    for Name, OldCaption in KeditMenuLabels {
        Caption := "设置: " . (Titles.HasKey(Name)?Titles[Name]:KeditMenuTitles[Name]) . " (" . Key_%Name% . ")"
        Menu, Tray, Rename, %OldCaption%, %Caption%
        KeditMenuLabels[Name] := Caption
    }
}

; Canonical identity for the first migrated shortcut; scope-aware conflict check.
CanonicalConsoleKey(Key) {
    Key := StrReplace(StrReplace(Key, "<!", "!"), ">!", "!")
    if (RegExMatch(Key, "i)^([~*$!^+#]*)(/|vkBF|vk6F|NumpadDiv)$", Part))
        return Part1 . "/"
    return Key
}

SetCompatibleHotkey(Key, Label := "", State := "On") {
    Key := CanonicalConsoleKey(Key)
    Keys := [Key]
    if (RegExMatch(Key, "^([~*$!^+#]*)/$", Part))
        Keys.Push(Part1 . "NumpadDiv")
    Applied := []
    try {
        for _, Binding in Keys {
            if (State = "Off" && Label = "") {
                Hotkey, %Binding%, Off, UseErrorLevel
            } else {
                Hotkey, %Binding%, %Label%, %State%
                Applied.Push(Binding)
            }
        }
    } catch e {
        for _, Binding in Applied
            Hotkey, %Binding%, Off, UseErrorLevel
        throw e
    }
}

NormalizeConsoleHotkey(Key) {
    Key := CanonicalConsoleKey(Key)
    if (!RegExMatch(Key, "i)^[~*$]*([!^+#]*)([^\s|]+)$", Match))
        return ""
    Base := Match2
    StringLower, Base, Base
    if (Base = "pause" || GetKeyVK(Base) = 19)
        return "reserved"
    if (!GetKeyVK(Base) && !RegExMatch(Base, "i)^(lbutton|rbutton|mbutton|xbutton1|xbutton2|wheelup|wheeldown|wheelleft|wheelright)$"))
        return ""
    Mods := ""
    for _, Symbol in ["^", "!", "+", "#"]
        if (InStr(Match1, Symbol))
            Mods .= Symbol
    VK := GetKeyVK(Base)
    return Mods . (VK ? "vk" . VK : Base)
}

SaveFindClipboardFromConsole(NewKey) {
    return SaveKeditHotkeyFromConsole("FindClipboard", NewKey)
}

SaveKeditHotkeyFromConsole(KeyName, NewKey, DefinitionAction := "GoTo", QuickPath := "") {
    global
    Labels := {ClipboardLocate:"Label_ClipboardLocate", InsertFlowNode:"Label_InsertFlowNode", RenumberBins:"Label_RenumberBins", FindClipboard:"Label_FindClipboard", GoToDef:"Label_GoToDef", ShiftF2:"Label_ShiftF2", AltF:"Label_AltF", CtrlW:"Label_CtrlW", AltA:"Label_AltA", ColumnInsert:"Label_ColumnInsert", ToggleComment:"Label_ToggleComment", SpacesToTabs:"Label_SpacesToTabs", SmartClick:"Label_SmartClick", RunPy:"Label_RunPy", SafeRobocopy:"Label_SafeRobocopy", CtrlQ:"Label_CtrlQ", VS_Peek:"Label_VS_DefinitionAction", VS_Back:"Label_VS_NavigateBack", VS_Build:"Label_VS_SendCtrlB", VS_ToggleComment:"Label_VS_ToggleComment", VS_BookmarkToggle:"Label_VS_BookmarkToggle", VS_BookmarkNext:"Label_VS_BookmarkNext", VS_BookmarkPrevious:"Label_VS_BookmarkPrevious", VS_BookmarkClear:"Label_VS_BookmarkClear", VS_Redo:"Label_VS_Redo"}
    if (!Labels.HasKey(KeyName))
        return 0
    TargetLabel := Labels[KeyName]
    IsVS := SubStr(KeyName,1,3) = "VS_"
    Context := KeyName = "ClipboardLocate" ? "ClipboardLocate" : IsVS ? "ahk_exe devenv.exe" : (KeyName = "RunPy" || KeyName = "SafeRobocopy") ? "ahk_class CabinetWClass" : KeyName = "CtrlQ" ? "" : "ahk_exe kedit.exe"
    if (DefinitionAction != "GoTo" && DefinitionAction != "Peek")
        return 2
    Critical
    NewKey := CanonicalConsoleKey(Trim(NewKey))
    Identity := NormalizeConsoleHotkey(NewKey)
    if (Identity = "")
        return 2
    if (Identity = "reserved")
        return 3
    if (KeyName = "CtrlQ" && (QuickPath = "" || InStr(QuickPath, "|") || InStr(QuickPath, "`n") || InStr(QuickPath, "`r")))
        return 5
    ScopeNames := IsVS ? ["VS_Peek","VS_Back","VS_Build","VS_ToggleComment","VS_BookmarkToggle","VS_BookmarkNext","VS_BookmarkPrevious","VS_BookmarkClear","VS_Redo","CtrlQ"]
        : (KeyName = "RunPy" || KeyName = "SafeRobocopy") ? ["RunPy","SafeRobocopy","ClipboardLocate","CtrlQ"]
        : ["GoToDef", "ShiftF2", "AltF", "CtrlW", "AltA", "ColumnInsert", "SmartClick", "ToggleComment", "SpacesToTabs", "FindClipboard", "RenumberBins", "InsertFlowNode", "ClipboardLocate", "CtrlQ"]
    if (KeyName = "CtrlQ")
        ScopeNames := ["GoToDef", "ShiftF2", "AltF", "CtrlW", "AltA", "ColumnInsert", "SmartClick", "ToggleComment", "SpacesToTabs", "FindClipboard", "RenumberBins", "InsertFlowNode", "ClipboardLocate", "RunPy", "SafeRobocopy", "VS_Peek", "VS_Back", "VS_Build", "VS_ToggleComment", "VS_BookmarkToggle", "VS_BookmarkNext", "VS_BookmarkPrevious", "VS_BookmarkClear", "VS_Redo"]
    for _, Name in ScopeNames {
        if (Name = KeyName)
            continue
        if (NormalizeConsoleHotkey(Key_%Name%) = Identity
            || ((InStr(NewKey, "*") || InStr(Key_%Name%, "*"))
            && RegExReplace(NormalizeConsoleHotkey(Key_%Name%), "^[!^+#]+") = RegExReplace(Identity, "^[!^+#]+")))
            return 3
    }
    OldKey := Key_%KeyName%
    PendingIni := IniFile . ".hotkey-pending"
    FileDelete, %PendingIni%
    if (FileExist(IniFile)) {
        FileCopy, %IniFile%, %PendingIni%, 1
        if (ErrorLevel)
            return 4
    }
    IniWrite, %NewKey%, %PendingIni%, Hotkeys, %KeyName%
    if (ErrorLevel) {
        FileDelete, %PendingIni%
        return 4
    }
    if (KeyName = "CtrlQ") {
        IniWrite, %QuickPath%, %PendingIni%, Settings, QuickPath
        if (ErrorLevel) {
            FileDelete, %PendingIni%
            return 4
        }
    }
    if (KeyName = "VS_Peek") {
        IniWrite, %DefinitionAction%, %PendingIni%, Settings, VSDefinitionAction
        if (ErrorLevel) {
            FileDelete, %PendingIni%
            return 4
        }
    }
    OldContext := KeyName = "VS_Peek" && OldKey = "MButton" ? "" : Context
    NewContext := KeyName = "VS_Peek" && NewKey = "MButton" ? "" : Context
    OldBinding := KeyName = "VS_Peek" && OldContext = "" ? "$MButton" : OldKey
    NewBinding := KeyName = "VS_Peek" && NewContext = "" ? "$MButton" : NewKey
    State := HotkeysSuspended ? "Off" : "On"
    SetConsoleHotkeyContext(OldContext)
    try {
        SetCompatibleHotkey(OldBinding, "", "Off")
        SetConsoleHotkeyContext(NewContext)
        SetCompatibleHotkey(NewBinding, TargetLabel, State)
    } catch e {
        try {
            SetConsoleHotkeyContext(OldContext)
            SetCompatibleHotkey(OldBinding, TargetLabel, State)
        }
        Hotkey, IfWinActive
        FileDelete, %PendingIni%
        return 2
    }
    FileMove, %PendingIni%, %IniFile%, 1
    if (ErrorLevel) {
        SetConsoleHotkeyContext(NewContext)
        SetCompatibleHotkey(NewBinding, "", "Off")
        SetConsoleHotkeyContext(OldContext)
            SetCompatibleHotkey(OldBinding, TargetLabel, State)
        Hotkey, IfWinActive
        FileDelete, %PendingIni%
        return 4
    }
    Hotkey, IfWinActive
    Key_%KeyName% := NewKey
    if (KeyName = "VS_Peek")
        VSDefinitionAction := DefinitionAction
    if (KeyName = "CtrlQ")
        Path_QuickOpen := QuickPath
    RefreshKeditMenus()
    return 1
}

ReceiveConsoleCommand(wParam, lParam, msg, hwnd) {
    global EnableAutoUpdateCheck, EnableOSD, IniFile
        , Key_GoToDef, Key_VS_BookmarkToggle, Key_VS_BookmarkNext
        , Key_VS_BookmarkPrevious, Key_VS_BookmarkClear, Key_VS_Redo

    DataSize := NumGet(lParam + 0, A_PtrSize, "UInt")
    DataPtr := NumGet(lParam + 0, A_PtrSize * 2, "Ptr")
    if (!DataPtr || DataSize < 2)
        return 0
    Command := StrGet(DataPtr, "UTF-16")
    if (SubStr(Command, 1, 20) = "save_find_clipboard|")
        return SaveFindClipboardFromConsole(SubStr(Command, 21))
    if (RegExMatch(Command, "^save_kedit_hotkey\|([A-Za-z0-9_]+)\|(.+)$", SaveMatch))
        return SaveKeditHotkeyFromConsole(SaveMatch1, SaveMatch2)
    if (RegExMatch(Command, "^save_vs_hotkey\|(VS_[A-Za-z]+)\|([^|]+)\|(GoTo|Peek)$", VSMatch))
        return SaveKeditHotkeyFromConsole(VSMatch1, VSMatch2, VSMatch3)
    if (RegExMatch(Command, "^save_other_hotkey\|(CtrlQ|RunPy|SafeRobocopy)\|([^|]+)\|(.*)$", OtherMatch))
        return SaveKeditHotkeyFromConsole(OtherMatch1, OtherMatch2, "GoTo", OtherMatch3)
    AppendConsoleCommandLog("received: " . Command)

    if (RegExMatch(Command, "^set_auto_update=(0|1)$", Match)) {
        EnableAutoUpdateCheck := Match1 + 0
        IniWrite, %EnableAutoUpdateCheck%, %IniFile%, Settings, EnableAutoUpdateCheck
        if (EnableAutoUpdateCheck) {
            Menu, Tray, Check, 自动检查更新
            SetTimer, AutoCheckForUpdateInitial, -30000
            SetTimer, AutoCheckForUpdate, 21600000
        } else {
            Menu, Tray, Uncheck, 自动检查更新
            SetTimer, AutoCheckForUpdateInitial, Off
            SetTimer, AutoCheckForUpdate, Off
        }
        AppendConsoleCommandLog("applied auto_update=" . EnableAutoUpdateCheck)
        return 1
    }

    if (RegExMatch(Command, "^set_osd=(0|1)$", Match)) {
        EnableOSD := Match1 + 0
        IniWrite, %EnableOSD%, %IniFile%, Settings, EnableOSD
        if (EnableOSD)
            Menu, Tray, Check, 开启屏幕操作提示 (OSD)
        else {
            Menu, Tray, Uncheck, 开启屏幕操作提示 (OSD)
            Gui, OSD:Destroy
        }
        AppendConsoleCommandLog("applied osd=" . EnableOSD)
        return 1
    }

    if (RegExMatch(Command, "^set_hotkey\|([A-Za-z0-9_]+)\|(.+)$", Match)) {
        KeyName := Match1
        NewKey := Match2
        Allowed := (KeyName = "GoToDef" || KeyName = "VS_BookmarkToggle"
            || KeyName = "VS_BookmarkNext" || KeyName = "VS_BookmarkPrevious"
            || KeyName = "VS_BookmarkClear" || KeyName = "VS_Redo")
        if (!Allowed || NewKey = "")
            return 0
        Key_%KeyName% := NewKey
        IniWrite, %NewKey%, %IniFile%, Hotkeys, %KeyName%
        UpdateHotkeys()
        AppendConsoleCommandLog("applied hotkey " . KeyName . "=" . NewKey)
        return 1
    }
    return 0
}

PollConsoleCommand:
    CommandPath := A_Temp . "\Kedit_Media\KeditConsoleCommand.txt"
    if (!FileExist(CommandPath))
        return
    FileRead, PendingCommand, %CommandPath%
    FileDelete, %CommandPath%
    Loop, Parse, PendingCommand, `n, `r
    {
        OneCommand := Trim(A_LoopField, "`r`n`t ")
        if (OneCommand != "")
            ReceiveConsoleTextCommand(OneCommand)
    }
return

ReceiveConsoleTextCommand(Command) {
    global EnableAutoUpdateCheck, EnableOSD, IniFile
        , Key_GoToDef, Key_VS_BookmarkToggle, Key_VS_BookmarkNext
        , Key_VS_BookmarkPrevious, Key_VS_BookmarkClear, Key_VS_Redo
    if (Command = "exit_for_update") {
        SetTimer, ConsoleExitForUpdate, -100
        return
    }
    if (Command = "check_updates") {
        SetTimer, ConsoleCheckUpdates, -1
        return
    }
    AppendConsoleCommandLog("file received: " . Command)
    if (RegExMatch(Command, "^set_auto_update=(0|1)$", Match)) {
        EnableAutoUpdateCheck := Match1 + 0
        IniWrite, %EnableAutoUpdateCheck%, %IniFile%, Settings, EnableAutoUpdateCheck
        if (EnableAutoUpdateCheck) {
            Menu, Tray, Check, 自动检查更新
            SetTimer, AutoCheckForUpdateInitial, -30000
            SetTimer, AutoCheckForUpdate, 21600000
        } else {
            Menu, Tray, Uncheck, 自动检查更新
            SetTimer, AutoCheckForUpdateInitial, Off
            SetTimer, AutoCheckForUpdate, Off
        }
        AppendConsoleCommandLog("file applied auto_update=" . EnableAutoUpdateCheck)
        return
    }
    if (RegExMatch(Command, "^set_osd=(0|1)$", Match)) {
        EnableOSD := Match1 + 0
        IniWrite, %EnableOSD%, %IniFile%, Settings, EnableOSD
        if (EnableOSD)
            Menu, Tray, Check, 开启屏幕操作提示 (OSD)
        else {
            Menu, Tray, Uncheck, 开启屏幕操作提示 (OSD)
            Gui, OSD:Destroy
        }
        AppendConsoleCommandLog("file applied osd=" . EnableOSD)
        return
    }
    if (RegExMatch(Command, "^set_hotkey\|([A-Za-z0-9_]+)\|(.+)$", Match)) {
        KeyName := Match1
        NewKey := Match2
        Allowed := (KeyName = "GoToDef" || KeyName = "VS_BookmarkToggle"
            || KeyName = "VS_BookmarkNext" || KeyName = "VS_BookmarkPrevious"
            || KeyName = "VS_BookmarkClear" || KeyName = "VS_Redo")
        if (!Allowed || NewKey = "")
            return
        Key_%KeyName% := NewKey
        IniWrite, %NewKey%, %IniFile%, Hotkeys, %KeyName%
        UpdateHotkeys()
        AppendConsoleCommandLog("file applied hotkey " . KeyName . "=" . NewKey)
    }
}

AppendConsoleCommandLog(Message) {
    LogPath := A_Temp . "\Kedit_Media\ConsoleCommand.log"
    FileAppend, %A_Now% %A_MSec% %Message%`n, %LogPath%
}

AutoCheckForUpdateInitial:
AutoCheckForUpdate:
    SilentUpdateCheck := true
    Gosub, CheckForUpdate
    SilentUpdateCheck := false
return

CheckForUpdate:
    ExistingConsole := DllCall("FindWindow", "Ptr", 0, "Str", "Kedit 中控", "Ptr")
    if (ExistingConsole) {
        DllCall("PostMessage", "Ptr", ExistingConsole, "UInt", 0x8004, "Ptr", A_ScriptHwnd, "Ptr", SilentUpdateCheck ? 1 : 0)
        ConsoleStateAttempts := 0
        SetTimer, SendConsoleState, 500
    } else {
        ConsoleUpdateLaunch := true
        ConsoleUpdateBackground := SilentUpdateCheck
        ConsoleKeditPage := 200
        Gosub, OpenConsoleRoute
        ConsoleUpdateLaunch := false
        ConsoleUpdateBackground := false
    }
return

LaunchVersionChecker:
    ; Gitea 是主要更新源；API 返回最新 Release 的完整 JSON。
    VersionURL := "https://gitea.evadd.xyz:88/api/v1/repos/EVADD/Kedit_GO_to_Def/releases/latest"

    VersionFile := A_Temp . "\version_check.txt"
    StatusFile := A_Temp . "\check_status.txt"
    CheckerAhk := A_Temp . "\kedit_checker.ahk"
    InterpreterPath := A_Temp . "\Kedit_Interpreter.exe"

    if (!FileExist(InterpreterPath))
        FileInstall, AutoHotkey.exe, %InterpreterPath%, 1

    FileDelete, %VersionFile%
    FileDelete, %StatusFile%
    if (CheckerPID)
        Process, Close, %CheckerPID%
    FileDelete, %CheckerAhk%

    ActualURL := VersionURL . "?t=" . A_TickCount

    ; 简单的版本检查脚本 (这个很短，直接写不会有问题)
    ScriptContent =
    (
    #NoTrayIcon
    SavePath := "%VersionFile%"
    StatusFile := "%StatusFile%"

    URLs := []
    URLs.Push("https://gitea.evadd.xyz:88/api/v1/repos/EVADD/Kedit_GO_to_Def/releases/latest?t=%A_TickCount%")
    URLs.Push("https://api.github.com/repos/Dengjiancong/Kedit_GO_to_Def/releases/latest?t=%A_TickCount%")

    Modes := []
    Modes.Push("127.0.0.1:7890")
    Modes.Push("127.0.0.1:7897")
    Modes.Push("127.0.0.1:10809")
    Modes.Push(0)

    IsSuccess := 0
    for URLIndex, URL in URLs {
        if (IsSuccess)
            break
        for index, Mode in Modes {
            try {
                whr := ComObjCreate("WinHttp.WinHttpRequest.5.1")
                whr.Open("GET", URL, true)
                whr.SetRequestHeader("User-Agent", "Mozilla/5.0 (Windows NT 10.0; Win64; x64)")
                whr.Option(9) := 2048
                if (Mode = 0)
                     whr.SetProxy(0)
                else
                    whr.SetProxy(2, Mode)
                whr.Send()
            whr.WaitForResponse(5)
                if (whr.Status == 200) {
                    FileAppend, `% whr.ResponseText, `%SavePath`%
                    SourceName := URLIndex = 1 ? "gitea" : "github"
                    FileAppend, `% "success|" . SourceName, `%StatusFile`%
                    IsSuccess := 1
                    break
                }
            } catch {
                continue
            }
        }
    }
    if (!IsSuccess)
        FileAppend, error, `%StatusFile`%
    ExitApp
    )
    FileAppend, %ScriptContent%, %CheckerAhk%

    if (WaitingGuiShown) {
        DisplayCount := RetryCount + 1
        GuiControl, WaitCard:, WaitText, 正在尝试多种连接方式 (%DisplayCount%/%MaxRetries%)...
    }

    CheckStartTime := A_TickCount
    Run, "%InterpreterPath%" "%CheckerAhk%", , , CheckerPID
    SetTimer, MonitorVersionCheck, 100
return

MonitorVersionCheck:
    if (!UpdateCheckSilent && !WaitingGuiShown && (A_TickCount - CheckStartTime > 2000)) {
        WaitingGuiShown := true
        GoSub, ShowConnectingGui
    }

    ; 子进程最多尝试 2 个来源 × 4 种连接方式，每次等待 5 秒。
    if (A_TickCount - CheckStartTime > 50000) {
        SetTimer, MonitorVersionCheck, Off
        RetryCount++
        if (RetryCount < MaxRetries) {
            GoSub, LaunchVersionChecker
            return
        } else {
            GoSub, CloseWaitGui
            if (!UpdateCheckSilent) {
                MsgBox, 20, 连接超时 - 需要诊断吗?, 尝试连接 Gitea 和 GitHub %MaxRetries% 次均无响应。`n请检查网络环境或开启代理。`n`n是否运行【网络连接诊断工具】来分析具体原因？
                IfMsgBox, Yes
                {
                    GoSub, LaunchNetworkDebugger
                }
            }
            IsCheckingUpdate := false
            return
        }
    }

    StatusFile := A_Temp . "\check_status.txt"
    if (FileExist(StatusFile)) {
        SetTimer, MonitorVersionCheck, Off
        if (WaitingGuiShown) {
            GoSub, CloseWaitGui
        }
        FileRead, Status, %StatusFile%
        FileDelete, %A_Temp%\kedit_checker.ahk
        FileDelete, %StatusFile%

        if (InStr(Status, "success")) {
            VersionFile := A_Temp . "\version_check.txt"
            FileRead, LatestVersion, %VersionFile%
            FileDelete, %VersionFile%
            LatestVersion := Trim(LatestVersion, " `t`n`r")
            LatestVersion := ExtractJsonString(LatestVersion, "tag_name")

            if (LatestVersion != "") {
                if (IsVersionNewer(LatestVersion, CurrentVersion)) {
                    IsNewVersion := true
                    if (InStr(Status, "|github"))
                        LatestDownloadURL := "https://github.com/Dengjiancong/Kedit_GO_to_Def/releases/download/" . LatestVersion . "/Kedit_GO_to_Def.exe"
                    else
                        LatestDownloadURL := "https://gitea.evadd.xyz:88/EVADD/Kedit_GO_to_Def/releases/download/" . LatestVersion . "/Kedit_GO_to_Def.exe"
                } else {
                    IsNewVersion := false
                }
                if (IsNewVersion || !UpdateCheckSilent)
                    GoSub, ShowUpdateGui
            } else {
                if (!UpdateCheckSilent)
                    MsgBox, 16, 错误, 获取到的版本号为空。
            }
        } else {
            RetryCount++
            if (RetryCount < MaxRetries) {
                GoSub, LaunchVersionChecker
                return
            }
            if (!UpdateCheckSilent)
                MsgBox, 16, 连接失败, 无法连接到 Gitea 或 GitHub。
        }
        IsCheckingUpdate := false
    }
return

ExtractJsonString(JsonText, KeyName) {
    Pattern := "i)""" . KeyName . """\s*:\s*""([^""]*)"""
    if (RegExMatch(JsonText, Pattern, Match))
        return Match1
    return ""
}

IsVersionNewer(Candidate, Installed) {
    CandidateParts := ParseKeditVersion(Candidate)
    InstalledParts := ParseKeditVersion(Installed)
    if (!CandidateParts || !InstalledParts)
        return false
    Loop, 4 {
        CandidatePart := CandidateParts[A_Index] + 0
        InstalledPart := InstalledParts[A_Index] + 0
        if (CandidatePart > InstalledPart)
            return true
        if (CandidatePart < InstalledPart)
            return false
    }
    return false
}

ParseKeditVersion(Version) {
    ; 允许测试标签后缀，例如 v18.30-Meme.v100_for_test。
    if (!RegExMatch(Version, "i)^v?(\d+)\.(\d+)(?:\.(\d+))?(?:-Meme\.v(\d+))?(?:[_-].*)?$", Match))
        return false
    ; 历史版本 v18.30-Meme.v009 与 Release v18.30.0 共存。
    ; Meme 修订号作为第 4 段比较，三段式 Release 的该段为 0。
    return [Match1 + 0, Match2 + 0, Match3 + 0, Match4 + 0]
}

CloseWaitGui:
    Gosub, KillAllMpv
    Gui, WaitBg:Destroy
    Gui, WaitCard:Destroy
    WaitingGuiShown := false
return

GetScale() {
    dpi := A_ScreenDPI
    if (dpi = "")
        dpi := 96
    return dpi / 96
}

; =======================================================
; 等待连接窗口
; =======================================================
ShowConnectingGui:
    Gui, WaitBg:Destroy
    Gui, WaitCard:Destroy
    Scale := GetScale()

    WaitVideoPath := GetTempPath("waiting.mp4")

    WinW := Round(952 * Scale)
    WinH := Round(540 * Scale)

    Gui, WaitBg:New, +HwndhMainBg -MinimizeBox -MaximizeBox -Caption -DPIScale
    Gui, WaitBg:Color, 000000
    Gui, WaitBg:Margin, 0, 0

    if (FileExist(WaitVideoPath)) {
        Gui, WaitBg:Add, Text, x0 y0 w%WinW% h%WinH% HwndhWaitContainer
    }

    Gui, WaitBg:Show, w%WinW% h%WinH% Center, Kedit 检查更新

    if (FileExist(WaitVideoPath)) {
        PlayMpvInGui(hWaitContainer, WaitVideoPath)
    }

    WinGetPos, BgX, BgY, , , ahk_id %hMainBg%

    ; --- 上层卡片 ---
    CardW := Round(210 * Scale)
    CardH := Round(210 * Scale)
    MarginRight := Round(30 * Scale)
    MarginBottom := Round(30 * Scale)

    OffsetX := WinW - CardW - MarginRight
    OffsetY := WinH - CardH - MarginBottom
    CardX := BgX + OffsetX
    CardY := BgY + OffsetY

    Gui, WaitCard:New, +Owner%hMainBg% +HwndhCard -Caption +ToolWindow -DPIScale
    Gui, WaitCard:Color, 151515
    Gui, WaitCard:Margin, 0, 0

    Gui, WaitCard:Font, s14 cWhite Bold, 微软雅黑
    TxtY1 := Round(80 * Scale)
    Gui, WaitCard:Add, Text, x0 y%TxtY1% w%CardW% Center BackgroundTrans, 请稍候...

    Gui, WaitCard:Font, s10 cWhite Norm
    TxtY2 := Round(15 * Scale)
    Gui, WaitCard:Add, Text, x0 y+%TxtY2% w%CardW% Center BackgroundTrans vWaitText, 正在连接 GitHub...

    Gui, WaitCard:Show, x%CardX% y%CardY% w%CardW% h%CardH% NoActivate

    WinSet, Region, 0-0 w%CardW% h%CardH% R20-20, ahk_id %hCard%

    OnMessage(0x201, "WM_LBUTTONDOWN")
    OnMessage(0x03, "WM_MOVE")
return

; =======================================================
; 更新界面
; =======================================================
ShowUpdateGui:
    Gui, BGVideoGui:Destroy
    Gui, CardPanel:Destroy
    Scale := GetScale()

    if (IsNewVersion) {
        VideoPath := GetTempPath("update_bg.mp4")
    } else {
        VideoPath := GetTempPath("latest_bg.mp4")
    }

    BtnYellowPath := GetTempPath("btn_yellow.png")

    WinW := Round(952 * Scale)
    WinH := Round(540 * Scale)

    Gui, BGVideoGui:New, +HwndhMainBg -MinimizeBox -MaximizeBox -Caption -DPIScale
    Gui, BGVideoGui:Color, 000000
    Gui, BGVideoGui:Margin, 0, 0

    if (FileExist(VideoPath)) {
        Gui, BGVideoGui:Add, Text, x0 y0 w%WinW% h%WinH% HwndhBGContainer
    }

    Gui, BGVideoGui:Show, w%WinW% h%WinH% Center, Kedit 更新窗口

    if (FileExist(VideoPath)) {
        PlayMpvInGui(hBGContainer, VideoPath)
    }

    WinGetPos, BgX, BgY, , , ahk_id %hMainBg%

    ; --- 上层卡片 ---
    CardW := Round(210 * Scale)
    CardH := Round(210 * Scale)
    MarginRight := Round(30 * Scale)
    MarginBottom := Round(30 * Scale)

    OffsetX := WinW - CardW - MarginRight
    OffsetY := WinH - CardH - MarginBottom

    CardX := BgX + OffsetX
    CardY := BgY + OffsetY

    Gui, CardPanel:New, +Owner%hMainBg% +HwndhCard -Caption +ToolWindow -DPIScale
    Gui, CardPanel:Color, 151515
    Gui, CardPanel:Margin, 0, 0

    Y_StartNew := Round(25 * Scale)
    Y_StartOld := Round(35 * Scale)
    Y_Gap1 := Round(15 * Scale)
    Y_Gap2 := Round(8 * Scale)
    Y_GapBtn := Round(18 * Scale)
    Y_GapLink := Round(12 * Scale)

    if (IsNewVersion) {
        Gui, CardPanel:Font, s14 cWhite Bold, 微软雅黑
        Gui, CardPanel:Add, Text, x0 y%Y_StartNew% w%CardW% Center BackgroundTrans, 发现新版本!
        Gui, CardPanel:Font, s10 cWhite Norm, 微软雅黑
        Gui, CardPanel:Add, Text, x0 y+%Y_Gap1% w%CardW% Center BackgroundTrans, 当前: %CurrentVersion%  →  最新: %LatestVersion%

        Gui, CardPanel:Font, s9 c888888 Norm
        Gui, CardPanel:Add, Text, x0 y+%Y_Gap2% w%CardW% Center BackgroundTrans, 是否立即下载并安装更新？

        BtnW := Round(130 * Scale)
        BtnH := Round(40 * Scale)
        BtnX := (CardW - BtnW) / 2

        Gui, CardPanel:Add, Picture, x%BtnX% y+%Y_GapBtn% w%BtnW% h%BtnH% gUpdateConfirmed vBtnImg BackgroundTrans, %BtnYellowPath%

        BtnTxtOffset := Round(9 * Scale)
        Gui, CardPanel:Font, s11 c222222 Bold
        Gui, CardPanel:Add, Text, xp yp+%BtnTxtOffset% w%BtnW% h25 Center BackgroundTrans gUpdateConfirmed vBtnTxt, 立即更新

        Gui, CardPanel:Font, s9 c666666 Underline
        Gui, CardPanel:Add, Text, x0 y+%Y_GapLink% w%CardW% Center gUpdateCanceled vLinkTxt, 暂不更新

        ProgressY := Round(135 * Scale)
        Gui, CardPanel:Font, s11 cWhite Bold
        Gui, CardPanel:Add, Text, x0 y%ProgressY% w%CardW% r2 Center BackgroundTrans vMyProgressTxt Hidden, 准备开始... 0`%

        ; 按钮区域
        HalfW := Round(CardW / 2)
        Gui, CardPanel:Font, s9 c888888 Underline
        Gui, CardPanel:Add, Text, x0 y+5 w%HalfW% Center BackgroundTrans gLaunchDebugFromUpdate vDebugBtn Hidden, [ 网络诊断 ]
        Gui, CardPanel:Add, Text, x+0 yp w%HalfW% Center BackgroundTrans gUpdateCanceled vCancelDownloadBtn Hidden, [ 取消下载 ]

    } else {
        Gui, CardPanel:Font, s14 cWhite Bold, 微软雅黑
        Gui, CardPanel:Add, Text, x0 y%Y_StartOld% w%CardW% Center BackgroundTrans, 当前已是最新版本

        Gui, CardPanel:Font, s11 cWhite Norm, 微软雅黑
        Gui, CardPanel:Add, Text, x0 y+20 w%CardW% Center BackgroundTrans, 版本号: %CurrentVersion%

        Gui, CardPanel:Font, s9 c888888 Norm
        Gui, CardPanel:Add, Text, x0 y+10 w%CardW% Center BackgroundTrans, 暂无可用更新，请尽情使用。

        BtnW := Round(130 * Scale)
        BtnH := Round(40 * Scale)
        BtnX := (CardW - BtnW) / 2

        Gui, CardPanel:Add, Picture, x%BtnX% y+25 w%BtnW% h%BtnH% gUpdateCanceled vBtnImg BackgroundTrans, %BtnYellowPath%

        BtnTxtOffset := Round(9 * Scale)
        Gui, CardPanel:Font, s11 c222222 Bold
        Gui, CardPanel:Add, Text, xp yp+%BtnTxtOffset% w%BtnW% h25 Center BackgroundTrans gUpdateCanceled vBtnTxt, 关 闭
    }

    Gui, CardPanel:Show, x%CardX% y%CardY% w%CardW% h%CardH% NoActivate

    WinSet, Region, 0-0 w%CardW% h%CardH% R20-20, ahk_id %hCard%
    WinSet, Redraw, , ahk_id %hCard%

    OnMessage(0x201, "WM_LBUTTONDOWN")
    OnMessage(0x03, "WM_MOVE")
return

LaunchDebugFromUpdate:
    GoSub, CloseUpdateGui
    GoSub, LaunchNetworkDebugger
return

; =======================================================
; ★★★ 确认下载 (FileInstall 版) ★★★
; =======================================================
UpdateConfirmed:
    GuiControl, Hide, BtnImg
    GuiControl, Hide, BtnTxt
    GuiControl, Hide, LinkTxt

    GuiControl, Show, MyProgressTxt
    GuiControl, Show, CancelDownloadBtn
    GuiControl, Show, DebugBtn

    GuiControl,, MyProgressTxt, % "正在寻找最佳线路... 0%"

    Global TargetBytes := TargetMB * 1024 * 1024
    UpdateTempFile := A_Temp . "\Update_Temp.exe"
    DownloaderAhk := A_Temp . "\kedit_downloader.ahk"
    StatusFile := A_Temp . "\kedit_down_status.txt"
    InterpreterPath := A_Temp . "\Kedit_Interpreter.exe"

    FileDelete, %DownloaderAhk%
    FileDelete, %StatusFile%
    FileDelete, %UpdateTempFile%

    if (!FileExist(InterpreterPath))
        FileInstall, AutoHotkey.exe, %InterpreterPath%, 1

    ; ★ 核心：释放外部下载脚本 (请确保 Kedit_Downloader_Template.ahk 存在于源码目录)
    FileInstall, Kedit_Downloader_Template.ahk, %DownloaderAhk%, 1

    if (LatestDownloadURL = "")
        LatestDownloadURL := "https://gitea.evadd.xyz:88/EVADD/Kedit_GO_to_Def/releases/latest/download/Kedit_GO_to_Def.exe"
    Run, "%InterpreterPath%" "%DownloaderAhk%" "%LatestDownloadURL%"
    SetTimer, MonitorShadowDownload, 100
return

; 监控下载进度
MonitorShadowDownload:
    Gui, CardPanel:Default
    StatusFile := A_Temp . "\kedit_down_status.txt"
    UpdateTempFile := A_Temp . "\Update_Temp.exe"

    FileGetSize, CurrentSize, %UpdateTempFile%
    if (ErrorLevel)
        CurrentSize := 0

    if (TargetMB > 0) {
        LocalTotalBytes := TargetMB * 1024 * 1024
        Percent := Floor((CurrentSize / LocalTotalBytes) * 100)
        if (Percent < 0)
            Percent := 0
        if (Percent > 99)
            Percent := 99
        SizeNow := Round(CurrentSize / 1024 / 1024, 2)

        if (CurrentSize == 0) {
            GuiControl,, MyProgressTxt, 正在下载 (代理缓冲中, 请稍候)...
        } else {
            GuiControl,, MyProgressTxt, 正在下载... %Percent%`%`n(%SizeNow% / %TargetMB% MB)
        }
    } else {
        SizeNow := Round(CurrentSize / 1024 / 1024, 2)
        GuiControl,, MyProgressTxt, 正在下载... 已获取: %SizeNow% MB
    }

    if (FileExist(StatusFile)) {
        SetTimer, MonitorShadowDownload, Off
        FileRead, Status, %StatusFile%
        FileDelete, %A_Temp%\kedit_downloader.ahk
        FileDelete, %StatusFile%

        if (InStr(Status, "success")) {
            FileGetSize, FinalSize, %UpdateTempFile%
            if (FinalSize < 102400) {
                MsgBox, 16, 错误, 下载文件校验失败(文件过小)。
                MsgBox, 调试信息: 正在查找的文件路径是`n%UpdateTempFile%`n当前大小: %FinalSize% 字节
                GoSub, CloseUpdateGui
                return
            }
            GuiControl,, MyProgressTxt, 下载完成 100`%
            Sleep, 1000
            GoSub, ExecuteUpdateBat
        } else {
            SetTimer, MonitorShadowDownload, Off
            MsgBox, 20, 下载失败 - 需要诊断吗?, 尝试了所有线路（含虚拟网卡直连优化）均无法下载。`n`n是否运行【网络连接诊断工具】来获取 Curl 和 WinHttp 的具体报错信息？`n(这将有助于分析是 DNS 问题还是端口拦截)`n
            IfMsgBox, Yes
            {
                GoSub, CloseUpdateGui
                GoSub, LaunchNetworkDebugger
                return
            }
            GoSub, CloseUpdateGui
        }
    }
return

ExecuteUpdateBat:
    UpdateTempFile := A_Temp . "\Update_Temp.exe"
    BatScript =
    (
    @echo off
    timeout /t 1 /nobreak >nul
    :loop
    del "%A_ScriptFullPath%" >nul 2>&1
    if exist "%A_ScriptFullPath%" goto loop
    move "%UpdateTempFile%" "%A_ScriptFullPath%"
    start "" "%A_ScriptFullPath%"
    del "%A_Temp%\updater.bat"
    )

    FileDelete, %A_Temp%\updater.bat
    FileAppend, %BatScript%, %A_Temp%\updater.bat
    Run, %A_Temp%\updater.bat, , Hide
ExitApp
return

UpdateCanceled:
CloseUpdateGui:
UpdateGuiGuiClose:
UpdateGuiGuiEscape:
    SetTimer, MonitorShadowDownload, Off
    Process, Close, kedit_downloader.ahk
    Run, taskkill /F /IM curl.exe,, Hide
    Sleep, 200
    UpdateTempFile := A_Temp . "\Update_Temp.exe"
    if (FileExist(UpdateTempFile)) {
        FileDelete, %UpdateTempFile%
    }
    Gui, CardPanel:Destroy
    Gui, BGVideoGui:Destroy
    Gui, WaitCard:Destroy
    Gui, WaitBg:Destroy
    IsCheckingUpdate := false
return

; =======================================================
; ★★★ 启动诊断工具 (FileInstall 版) ★★★
; =======================================================
LaunchNetworkDebugger:
    DebugAhkPath := A_Temp . "\Kedit_Debug_Tool.ahk"
    InterpreterPath := A_Temp . "\Kedit_Interpreter.exe"

    if (!FileExist(InterpreterPath))
        FileInstall, AutoHotkey.exe, %InterpreterPath%, 1

    FileDelete, %DebugAhkPath%

    ; ★ 核心：释放外部诊断脚本 (请确保 Kedit_Debug_Tool_Template.ahk 存在于源码目录)
    FileInstall, Kedit_Debug_Tool_Template.ahk, %DebugAhkPath%, 1

    Run, "%InterpreterPath%" "%DebugAhkPath%"
return

; [新增代码] =======================================================
; 资源管理器 - 运行 Python 脚本逻辑
; =======================================================
LogSafeRobocopyDiagnostic(Stage, Detail := "") {
    global CurrentVersion
    Path := A_Temp . "\Kedit-SafeRobocopy-" . DllCall("GetCurrentProcessId") . ".log"
    FileAppend, % A_Now . " " . A_MSec . " " . CurrentVersion . " " . Stage . " " . Detail . "`n", %Path%, UTF-8
}

Label_SafeRobocopy:
    if (SafeRobocopyBusy)
        return
    WinGet, ExplorerHwnd, ID, A
    LogSafeRobocopyDiagnostic("trigger", "hwnd=" . ExplorerHwnd)
    UsageHit("SafeRobocopy")
    SafeRobocopyBusy := true
    try {
        if (A_IsCompiled) {
            SafeCopyDir := A_Temp . "\Kedit\SafeCopy\" . CurrentVersion
            FileCreateDir, %SafeCopyDir%
            SafeCopyPath := SafeCopyDir . "\Kedit_SafeCopy.exe"
            if (!FileExist(SafeCopyPath))
                FileInstall, Kedit.SafeCopy\bin\Kedit_SafeCopy.exe, %SafeCopyPath%, 0
        } else {
            SafeCopyPath := A_ScriptDir . "\Kedit_SafeCopy_" . CurrentVersion . ".exe"
        }
        if (!FileExist(SafeCopyPath))
            throw Exception("找不到安全批量复制程序，请先运行 Build-Kedit.cmd。")
        LogSafeRobocopyDiagnostic("helper-ready", SafeCopyPath)
        RunWait, "%SafeCopyPath%" --explorer-hwnd %ExplorerHwnd%,, UseErrorLevel
        LogSafeRobocopyDiagnostic("helper-exit", "code=" . ErrorLevel)
        if (ErrorLevel != 0)
            MsgBox, 16, 安全批量复制, 安全批量复制窗口异常退出。请重新打开快捷键程序后再试。
    } catch e {
        LogSafeRobocopyDiagnostic("error", e.Message)
        MsgBox, 16, 安全批量复制, % "启动失败：" . e.Message
    } finally {
        SafeRobocopyBusy := false
    }
return

Label_RunPy:
    UsageHit("RunPy")
    ; 1. 获取选中文件路径
    Clipboard := ""
    Send, ^c
    ClipWait, 0.5
    if (ErrorLevel)
        return

    FullPath := Clipboard
    SplitPath, FullPath, Name, Dir, Ext, NameNoExt

    ; 2. 安全检查：只允许 .py 文件 (可根据需要注释掉)
    if (Ext != "py" && Ext != "pyw") {
        ShowOSD("非 Python 文件: " . Ext)
        return
    }

    ShowOSD("运行脚本: " . Name)

    ; 3. 打开 CMD 并运行
    ; /k 保持窗口，方便看 print 输出
    Run, %ComSpec% /k title Python Run [%NameNoExt%] && py "%Name%", %Dir%
return

; =======================================================
; Ctrl+Q打开指定路径
; =======================================================

SetPath_QuickOpen:
    ; 弹出文件夹选择框，默认定位到当前设置的路径
    FileSelectFolder, SelectedFolder, *%Path_QuickOpen%, 3, 请选择 Ctrl+Q 要打开的目标文件夹:

    ; 如果用户选了路径（没有点取消）
    if (SelectedFolder != "") {
        Path_QuickOpen := SelectedFolder
        IniWrite, %Path_QuickOpen%, %IniFile%, Settings, QuickPath
        MsgBox, 64, 设置成功, 快捷打开路径已更新为:`n%Path_QuickOpen%
    }
return

; =======================================================
; OSD (On-Screen Display) 操作反馈系统
; =======================================================
ToggleOSD:
    EnableOSD := !EnableOSD
    if (EnableOSD) {
        Menu, Tray, Check, 开启屏幕操作提示 (OSD)
        ShowOSD("屏幕提示已开启", 1200, "noCompanion")
    } else {
        Menu, Tray, Uncheck, 开启屏幕操作提示 (OSD)
        StopCompanionAnimation()
        ShowOSD("屏幕提示已关闭", 1200, "noCompanion")
    }
    IniWrite, %EnableOSD%, %IniFile%, Settings, EnableOSD
return

ToggleCompanionOSD:
    EnableCompanionOSD := !EnableCompanionOSD
    if (EnableCompanionOSD) {
        Menu, Tray, Check, 开启陪伴表情 (OSD)
        ShowOSD("陪伴表情已开启", 1200, "noCompanion")
    } else {
        Menu, Tray, Uncheck, 开启陪伴表情 (OSD)
        StopCompanionAnimation()
        ShowOSD("陪伴表情已关闭", 1200, "noCompanion")
    }
    IniWrite, %EnableCompanionOSD%, %IniFile%, Settings, EnableCompanionOSD
return

ToggleCompanionAnimation:
    EnableCompanionAnimation := !EnableCompanionAnimation
    if (EnableCompanionAnimation) {
        Menu, Tray, Check, 启用亚托莉猫猫动画
        EnsureCompanionAnimationFrames()
        EnsureCompanionAnimationFrames("atri2")
        EnsureCompanionAnimationFrames("atri3")
    } else {
        Menu, Tray, Uncheck, 启用亚托莉猫猫动画
        StopCompanionAnimation()
    }
    IniWrite, %EnableCompanionAnimation%, %IniFile%, Settings, EnableCompanionAnimation
    ShowOSD(EnableCompanionAnimation ? "亚托莉猫猫动画已开启" : "亚托莉猫猫动画已关闭"
        , 1200, "noCompanion")
return

SetCompanionChance15:
    SetCompanionChance(15)
return

SetCompanionChance25:
    SetCompanionChance(25)
return

SetCompanionChance50:
    SetCompanionChance(50)
return

SetCompanionChance100:
    SetCompanionChance(100)
return

PreviewCompanionSuccess:
    ShowCompanionOSD(GetTempPath("companion_success.png"), 2500)
return

PreviewCompanionQuestion:
    ShowCompanionOSD(GetTempPath("companion_question.png"), 2500)
return

PreviewCompanionBusy:
    ShowCompanionOSD(GetTempPath("companion_busy.png"), 2500)
return

PreviewAtriCatAnimation:
    StartCompanionAnimation(2500, false)
return

PreviewAltFAnimation:
    StartCompanionAnimation(2500, false, "atri3")
return

PreviewSmartClickBurstAnimation:
    StartCompanionAnimation(2500, false, "atri2")
return

HideCompanionOSD:
    StopCompanionAnimation()
return

AdvanceCompanionAnimation:
    if (!CompanionAnimationActive)
        return

    ; 按实际经过时间定位帧，而不是按定时器触发次数累加，避免播放逐渐变慢。
    FrameIndex := Mod(Floor((A_TickCount - CompanionAnimationStartTick) / 30), CompanionAnimationFrameCount)
    if (FrameIndex != CompanionAnimationLastFrame) {
        GuiControl, CompanionOSD:, CompanionPicture, % CompanionAnimationFrames[FrameIndex + 1]
        CompanionAnimationLastFrame := FrameIndex
    }
return

SetCompanionChance(NewChance) {
    global CompanionChance, IniFile
    CompanionChance := NewChance
    IniWrite, %CompanionChance%, %IniFile%, Settings, CompanionChance
    UpdateCompanionChanceMenu()
    ShowOSD("表情出现频率: " . CompanionChance . "%", 1200, "noCompanion")
}

UpdateCompanionChanceMenu() {
    global CompanionChance
    Menu, CompanionChanceMenu, Uncheck, 低频（15％）
    Menu, CompanionChanceMenu, Uncheck, 标准（25％）
    Menu, CompanionChanceMenu, Uncheck, 较多（50％）
    Menu, CompanionChanceMenu, Uncheck, 每次（100％）

    if (CompanionChance = 15)
        Menu, CompanionChanceMenu, Check, 低频（15％）
    else if (CompanionChance = 50)
        Menu, CompanionChanceMenu, Check, 较多（50％）
    else if (CompanionChance = 100)
        Menu, CompanionChanceMenu, Check, 每次（100％）
    else
        Menu, CompanionChanceMenu, Check, 标准（25％）
}

; =======================================================
; OSD (On-Screen Display) 操作反馈系统 (支持自定义时长)
; =======================================================
; Desktop-pet protocol v1: fixed numeric events, no copied text or synchronous IPC.
NotifyDesktopPet(Text) {
    static LastNotify := 0
    if (InStr(Text, "快捷键已屏蔽"))
        EventId := 6
    else if (InStr(Text, "快捷键已恢复"))
        EventId := 7
    else if (InStr(Text, "Definition"))
        EventId := 1
    else if (InStr(Text, "Bookmark"))
        EventId := 2
    else if (InStr(Text, "Redo"))
        EventId := 3
    else if (InStr(Text, "Find"))
        EventId := 4
    else if (InStr(Text, "Done") || InStr(Text, "完成"))
        EventId := 8
    else
        EventId := 5
    if (EventId != 6 && EventId != 7 && A_TickCount - LastNotify < 400)
        return
    PetConsole := DllCall("FindWindow", "Ptr", 0, "Str", "Kedit 中控", "Ptr")
    if (!PetConsole)
        return
    LastNotify := A_TickCount
    DllCall("PostMessage", "Ptr", PetConsole, "UInt", 0x8001, "Ptr", EventId, "Ptr", 0)
}

ShowOSD(Text, DisplayTime := 1200, CompanionCue := "") {  ; 可指定某个快捷键的专属动画
    Global EnableOSD
    NotifyDesktopPet(Text)
    if (!EnableOSD)
        return

    MaybeShowCompanion(Text, DisplayTime, CompanionCue)

    Gui, OSD:Destroy
    Gui, OSD:New, +AlwaysOnTop +ToolWindow -Caption +HwndhOSD +E0x20
    Gui, OSD:Color, 1F1F1F
    Gui, OSD:Font, s11 cWhite Bold, 微软雅黑

    TextW := StrLen(Text) * 10 + 40
    if (TextW < 140)
        TextW := 140

    Gui, OSD:Add, Text, x0 y9 w%TextW% Center BackgroundTrans, %Text%
    SysGet, Sw, 0
    SysGet, Sh, 1
    ; PosX: 距离屏幕左边缘 50 像素
    PosX := 50
    ; PosY: 距离屏幕顶端 88% 的位置 (即底部偏上一点)
    PosY := Sh * 0.88

    Gui, OSD:Show, NoActivate x%PosX% y%PosY% w%TextW% h40
    ; The HWND must be visible before WinSet when DetectHiddenWindows is Off.
    ; Cosmetic failures must never abort the caller's editing operation.
    try {
        WinSet, Transparent, Off, ahk_id %hOSD%
        WinSet, Region, , ahk_id %hOSD%
    } catch osdError {
        FlowInsertTrace("OSD decoration skipped: " . osdError.What . "; " . osdError.Message)
    }

    ; ★ 核心逻辑：如果传入的时间大于 0，才启动消失倒计时
    ; 如果传入 0，OSD 就会一直悬浮在屏幕上，直到下一次调用 ShowOSD
    SetTimer, FadeOutOSD, Off
    if (DisplayTime > 0) {
        SetTimer, FadeOutOSD, -%DisplayTime%
    }
    return

    FadeOutOSD:
    Gui, OSD:Destroy
    StopCompanionAnimation()
    return
}

MaybeShowCompanion(Text, DisplayTime, CompanionCue := "") {
    global EnableCompanionOSD, EnableCompanionAnimation, CompanionChance
        , CompanionCooldown, LastSuccessCompanionTick

    ; 新提示到来时先清除旧表情，避免“处理中”的常驻图片残留。
    StopCompanionAnimation()
    SetTimer, HideCompanionOSD, Off

    ; 菜单设置反馈不算成功提示，避免刚开启后立刻占用 15 秒冷却。
    if (CompanionCue = "noCompanion")
        return

    if (!EnableCompanionOSD)
        return

    FeedbackType := ClassifyCompanionFeedback(Text)
    if (FeedbackType = "question") {
        CompanionFile := "companion_question.png"
    } else if (FeedbackType = "busy") {
        CompanionFile := "companion_busy.png"
    } else {
        CompanionFile := "companion_success.png"
    }

    if (FeedbackType = "success") {
        if (CompanionChance <= 0)
            return

        ; “每次”档不受冷却限制；其他档仅统计成功表情的上次出现时间。
        ; 中键四连击的专属动画跳过普通成功表情冷却，但仍接受概率筛选。
        BypassCooldown := (CompanionCue = "atri2" && EnableCompanionAnimation)
        if (!BypassCooldown && IsSuccessCompanionCoolingDown(CompanionChance, CompanionCooldown
            , LastSuccessCompanionTick, A_TickCount))
            return

        Random, CompanionRoll, 1, 100
        if (CompanionRoll > CompanionChance)
            return
    }

    AnimationKind := (CompanionCue = "atri2" || CompanionCue = "atri3")
        ? CompanionCue : "atri"
    if (FeedbackType = "success" && EnableCompanionAnimation
        && EnsureCompanionAnimationFrames(AnimationKind)) {
        if (StartCompanionAnimation(DisplayTime, true, AnimationKind)) {
            LastSuccessCompanionTick := A_TickCount
            return
        }
    }

    CompanionPath := GetTempPath(CompanionFile)
    if (!FileExist(CompanionPath))
        return

    if (FeedbackType = "success")
        LastSuccessCompanionTick := A_TickCount
    ; 使用文字 OSD 的同一个 DisplayTime，并由文字 OSD 的淡出定时器统一关闭。
    ShowCompanionOSD(CompanionPath, DisplayTime, true)
}

ClassifyCompanionFeedback(Text) {
    ; 错误与无需操作优先于“正在”等进度词，避免混合提示归错类。
    if (InStr(Text, "Error", false) || InStr(Text, "错误") || InStr(Text, "未选")
        || InStr(Text, "无需") || InStr(Text, "不存在") || InStr(Text, "超时")
        || InStr(Text, "失败") || InStr(Text, "请跨行选择")
        || InStr(Text, "非 Python 文件"))
        return "question"

    if (InStr(Text, "正在") || InStr(Text, "稍候") || InStr(Text, "⏳"))
        return "busy"

    return "success"
}

IsSuccessCompanionCoolingDown(Chance, CooldownSeconds, LastTick, CurrentTick) {
    if (Chance >= 100 || LastTick <= 0)
        return false
    return CurrentTick - LastTick < CooldownSeconds * 1000
}

EnsureCompanionAnimationFrames(AnimationKind := "atri") {
    global CompanionAnimationCache
    if (CompanionAnimationCache.HasKey(AnimationKind))
        return true

    if (AnimationKind = "atri") {
        FrameCount := 30
        FilePrefix := "atri_cat_"
    } else if (AnimationKind = "atri2") {
        FrameCount := 37
        FilePrefix := "my_cat2_"
    } else if (AnimationKind = "atri3") {
        FrameCount := 44
        FilePrefix := "my_cat3_"
    } else {
        return false
    }

    FramePaths := []
    Loop, %FrameCount% {
        FrameNumber := A_Index - 1
        FileName := FilePrefix . (FrameNumber < 10 ? "0" : "") . FrameNumber . ".png"
        FramePath := GetTempPath(FileName)
        if (!FileExist(FramePath))
            return false
        FramePaths.Push(FramePath)
    }

    CompanionAnimationCache[AnimationKind] := FramePaths
    return true
}

StopCompanionAnimation() {
    global CompanionAnimationActive, CompanionAnimationLastFrame
    SetTimer, AdvanceCompanionAnimation, Off
    SetTimer, HideCompanionOSD, Off
    CompanionAnimationActive := false
    CompanionAnimationLastFrame := -1
    Gui, CompanionOSD:Destroy
}

StartCompanionAnimation(DisplayTime, SyncWithText := false, AnimationKind := "atri") {
    global CompanionAnimationActive, CompanionAnimationStartTick
        , CompanionAnimationLastFrame, CompanionAnimationFrames
        , CompanionAnimationFrameCount, CompanionAnimationCache, CompanionPicture
    if (!EnsureCompanionAnimationFrames(AnimationKind))
        return false

    StopCompanionAnimation()
    CompanionAnimationFrames := CompanionAnimationCache[AnimationKind]
    CompanionAnimationFrameCount := CompanionAnimationFrames.Length()
    ImageSize := 180
    FirstFrame := CompanionAnimationFrames[1]
    Gui, CompanionOSD:New, +AlwaysOnTop +ToolWindow -Caption +HwndhCompanionOSD +E0x20
    Gui, CompanionOSD:Margin, 0, 0
    Gui, CompanionOSD:Color, 010203
    Gui, CompanionOSD:Add, Picture, vCompanionPicture x0 y0 w%ImageSize% h%ImageSize% BackgroundTrans, %FirstFrame%

    SysGet, CompanionScreenH, 1
    CompanionX := 45
    CompanionY := Round(CompanionScreenH * 0.88) - ImageSize - 8
    if (CompanionY < 0)
        CompanionY := 0
    Gui, CompanionOSD:Show, NoActivate x%CompanionX% y%CompanionY% w%ImageSize% h%ImageSize%
    WinSet, TransColor, 010203 255, ahk_id %hCompanionOSD%

    CompanionAnimationStartTick := A_TickCount
    CompanionAnimationLastFrame := 0
    CompanionAnimationActive := true
    SetTimer, AdvanceCompanionAnimation, 10
    if (!SyncWithText && DisplayTime > 0)
        SetTimer, HideCompanionOSD, -%DisplayTime%
    return true
}

ShowCompanionOSD(ImagePath, DisplayTime, SyncWithText := false) {
    ImageSize := 180
    StopCompanionAnimation()
    Gui, CompanionOSD:New, +AlwaysOnTop +ToolWindow -Caption +HwndhCompanionOSD +E0x20
    Gui, CompanionOSD:Margin, 0, 0
    Gui, CompanionOSD:Color, 010203
    Gui, CompanionOSD:Add, Picture, x0 y0 w%ImageSize% h%ImageSize% BackgroundTrans, %ImagePath%

    SysGet, CompanionScreenW, 0
    SysGet, CompanionScreenH, 1
    CompanionX := 45
    CompanionY := Round(CompanionScreenH * 0.88) - ImageSize - 8
    if (CompanionY < 0)
        CompanionY := 0

    Gui, CompanionOSD:Show, NoActivate x%CompanionX% y%CompanionY% w%ImageSize% h%ImageSize%
    WinSet, TransColor, 010203 255, ahk_id %hCompanionOSD%

    SetTimer, HideCompanionOSD, Off
    ; 托盘手动预览使用独立定时器；自动表情由文字 OSD 定时器同步关闭。
    if (!SyncWithText && DisplayTime > 0)
        SetTimer, HideCompanionOSD, -%DisplayTime%
}

; =======================================================
; “关于”窗口 UI 实现 (修复标签报错 + 系统阴影 + 保持自定义参数)
; =======================================================
ShowAboutGui:
    Gui, AboutGui:Destroy
    Scale := GetScale()

    ; --- 1. 基础尺寸预计算 (完全保留你的自定义参数) ---
    vWinW      := Round(400 * Scale)    ;宽度
    vWinH      := Round(280 * Scale)    ;总高度
    vTopH      := Round(180 * Scale)    ;视频区域高度
    vIconSize  := Round(60 * Scale)     ;头像尺寸

    vMarginX   := Round(15 * Scale)     ;
    vIconY     := vTopH + Round(20 * Scale) ;头像下移

    vTextX     := vMarginX + vIconSize + Round(15 * Scale)
    vTextY     := vTopH + Round(25 * Scale)
    vLinkY     := vTextY + Round(20 * Scale)

    vVerY      := vWinH - Round(25 * Scale)

    vBtnW      := Round(60 * Scale)
    vBtnX      := vWinW - vMarginX - vBtnW
    vBtnY      := vVerY

    ; --- 2. 创建窗口 ---
    Gui, AboutGui:New, +HwndhAboutGui -Caption +ToolWindow -DPIScale
    Gui, AboutGui:Color, White

    ; ★ 增加系统级阴影 ★
    DllCall("SetClassLong", "Ptr", hAboutGui, "Int", -26, "Ptr", DllCall("GetClassLong", "Ptr", hAboutGui, "Int", -26) | 0x20000)

    ; 上半部分：MPV 容器
    Gui, AboutGui:Add, Text, x0 y0 w%vWinW% h%vTopH% HwndhAboutVideoContainer

    ; --- 3. 圆形 Logo 区域 ---
    vLogoPath := GetTempPath("logo.png")
    if (FileExist(vLogoPath)) {
        Gui, AboutGui:Add, Picture, x%vMarginX% y%vIconY% w%vIconSize% h%vIconSize% HwndhLogo BackgroundTrans, %vLogoPath%
    } else {
        Gui, AboutGui:Add, Progress, x%vMarginX% y%vIconY% w%vIconSize% h%vIconSize% Background0088EE HwndhLogo Disabled, 0
    }

    WinSet, Region, % "0-0 w" vIconSize " h" vIconSize " E", ahk_id %hLogo%

    ; --- 4. 文本信息 ---
    Gui, AboutGui:Font, s9 c000000 Norm, 微软雅黑
    Gui, AboutGui:Add, Text, x%vTextX% y%vTextY% BackgroundTrans, 项目链接:

    Gui, AboutGui:Font, s9 c0055AA Bold Underline
    vLinkW := vWinW - vTextX - vMarginX
    ; ★ 修复核心：将 gOpenGitHub 放在选项最后，并确保与前一个选项有空格，防止解析错误 ★
    Gui, AboutGui:Add, Text, x%vTextX% y%vLinkY% w%vLinkW% h18 BackgroundTrans gOpenGitHub, https://github.com/Dengjiancong/Kedit_GO_to_Def

    ; --- 5. 底部状态行 ---
    Gui, AboutGui:Font, s8 c888888 Norm, 微软雅黑
    Gui, AboutGui:Add, Text, % "x0 y" vVerY " w" vWinW " Center BackgroundTrans", % "Version " . CurrentVersion

    ; 关闭按钮 (同样将 g 标签放在最后)
    Gui, AboutGui:Add, Text, x%vBtnX% y%vBtnY% w%vBtnW% Right BackgroundTrans gAboutGuiGuiClose, [ 关闭 ]

    ; --- 6. 最终显示与效果 ---
    Gui, AboutGui:Show, w%vWinW% h%vWinH% Center, 关于 Kedit 助手
    WinSet, Region, % "0-0 w" vWinW " h" vWinH " R20-20", ahk_id %hAboutGui%

    vAboutVideoPath := GetTempPath("side.mp4")
    if (FileExist(vAboutVideoPath)) {
        PlayMpvInGui(hAboutVideoContainer, vAboutVideoPath)
    }

    OnMessage(0x201, "WM_LBUTTONDOWN")
return

; ★ 确保这两个标签存在且在 ShowAboutGui 函数体之外 ★
OpenGitHub:
    Gosub, KillAllMpv
    Gui, AboutGui:Destroy
    Run, https://github.com/Dengjiancong/Kedit_GO_to_Def
return

AboutGuiGuiEscape:
AboutGuiGuiClose:
    Gosub, KillAllMpv
    Gui, AboutGui:Destroy
return

CloseOwnedConsole(Reason, Code) {
    Console := DllCall("FindWindow", "Ptr", 0, "Str", "Kedit 中控", "Ptr")
    if (!Console)
        return 0
    ; A synchronous handshake lets the user resolve unsaved edits before exit/reload.
    Result := DllCall("SendMessage", "Ptr", Console, "UInt", 0x8003, "Ptr", A_ScriptHwnd, "Ptr", 0, "Ptr")
    if (Result = 0)
        return 1
    if (Result = 1) {
        WinGet, ConsolePid, PID, ahk_id %Console%
        if (ConsolePid)
            Process, WaitClose, %ConsolePid%, 5
    }
    return 0
}


; ===== Local usage statistics v1: aggregate only, never source/clipboard data =====
UsageFlushTimer:
    UsageFlush()
return

UsageInitialize() {
    global UsageDirectory, UsageGeneration, UsageRows, UsageFile, UsageDirty
    UsageDirectory := A_AppData . "\Kedit\Usage"
    UsageRows := {}
    UsageGeneration := ""
    UsageDirty := false
    UsageFile := DllCall("GetCurrentProcessId") . "-" . A_Now . "-" . A_TickCount
    try {
        FileCreateDir, %UsageDirectory%
        ; CREATE_NEW prevents concurrent readers from overwriting the generation.
        GenFile := UsageDirectory . "\generation.txt"
        Handle := DllCall("CreateFile", "Str", GenFile, "UInt", 0x40000000, "UInt", 7, "Ptr", 0, "UInt", 1, "UInt", 0x80, "Ptr", 0, "Ptr")
        if (Handle != -1) {
            Data := A_Now . "_" . UsageFile
            VarSetCapacity(Bytes, StrPut(Data, "UTF-8"))
            Count := StrPut(Data, &Bytes, "UTF-8") - 1
            DllCall("WriteFile", "Ptr", Handle, "Ptr", &Bytes, "UInt", Count, "UIntP", Written, "Ptr", 0)
            DllCall("CloseHandle", "Ptr", Handle)
        }
        UsageCheckGeneration()
    } catch e {
        ; Statistics must never interrupt a shortcut.
    }
}

UsageCheckGeneration() {
    global UsageDirectory, UsageGeneration, UsageRows, UsageDirty
    FileRead, Generation, %UsageDirectory%\generation.txt
    Generation := Trim(Generation, "`r`n `t")
    if (!RegExMatch(Generation, "^[0-9]{14}_[A-Za-z0-9-]+$"))
        return false
    if (Generation != UsageGeneration) {
        UsageGeneration := Generation
        UsageRows := {}
        UsageDirty := true
    }
    return true
}

UsageHit(Id, Success := false, Token := "") {
    global UsageGeneration, UsageRows, UsageDirty
    WasCritical := A_IsCritical
    Critical
    try {
        if (!UsageCheckGeneration())
            return ""
        if (Success) {
            Parts := StrSplit(Token, ":")
            if (Parts[1] != UsageGeneration || !UsageRows.HasKey(Parts[2]))
                return ""
            Row := UsageRows[Parts[2]]
            if (Row.Success < Row.Count)
                Row.Success++
        } else {
            Local := A_Now
            Offset := Local
            EnvSub, Offset, %A_NowUTC%, Minutes
            Bucket := SubStr(Local, 1, 10) . "|" . Id . "|" . Offset
            if (!UsageRows.HasKey(Bucket))
                UsageRows[Bucket] := {Count:0, Success:0}
            UsageRows[Bucket].Count++
            Token := UsageGeneration . ":" . Bucket
        }
        UsageDirty := true
        return Token
    } catch e {
        return ""
    } finally {
        if (WasCritical)
            Critical, %WasCritical%
        else
            Critical, Off
    }
}

UsageFlush() {
    global UsageDirectory, UsageGeneration, UsageRows, UsageFile, UsageDirty
    WasCritical := A_IsCritical
    Critical
    try {
        if (!UsageCheckGeneration() || !UsageDirty)
            return
        Text := "KEDIT_USAGE_V1|" . UsageGeneration . "`n"
        for Bucket, Row in UsageRows
            Text .= Bucket . "|" . Row.Count . "|" . Row.Success . "`n"
        File := UsageDirectory . "\" . UsageGeneration . "_" . UsageFile . ".tsv"
        Temp := File . ".tmp"
        Stream := FileOpen(Temp, "w", "UTF-8-RAW")
        if (!IsObject(Stream))
            return
        Stream.Write(Text)
        DllCall("FlushFileBuffers", "Ptr", Stream.__Handle)
        Stream.Close()
        if (FileExist(File))
            FileCopy, %File%, %File%.bak, 1
        if (DllCall("MoveFileEx", "Str", Temp, "Str", File, "UInt", 9))
            UsageDirty := false
    } catch e {
        ; Keep dirty data in memory and retry on next timer.
    } finally {
        if (WasCritical)
            Critical, %WasCritical%
        else
            Critical, Off
    }
}

UsageExit(Reason, Code) {
    UsageFlush()
    return 0
}

Label_UsagePause:
    UsageHit("Pause")
    Gosub, ToggleManagedHotkeys
return

ConsoleCheckUpdates:
    SilentUpdateCheck := false
    Gosub, CheckForUpdate
return

ConsoleExitForUpdate:
    ExitApp
return

; Signal only after auto-execute completed and the main message loop dispatched a timer.
ConfirmUpdateStartup:
    if (!StartupHotkeysOK)
        return
    for index, argument in A_Args {
        if (argument = "--update-ready" && index < A_Args.Length()) {
            ReadyName := A_Args[index + 1]
            if (!RegExMatch(ReadyName, "^Local\\KeditUpdateReady_[a-f0-9]{32}$"))
                return
            ReadyHandle := DllCall("OpenEvent", "UInt", 2, "Int", false, "Str", ReadyName, "Ptr")
            if (ReadyHandle) {
                DllCall("SetEvent", "Ptr", ReadyHandle)
                DllCall("CloseHandle", "Ptr", ReadyHandle)
            }
            return
        }
    }
return

; Legacy installers retain a fixed backup. Only a normal compiled startup may clean it.
SchedulePreviousCleanup() {
    global PreviousCleanupPath, PreviousCleanupStamp, PreviousCleanupSize, PreviousCleanupAttempts
    if (!A_IsCompiled)
        return
    for _, argument in A_Args
        if (argument = "--update-ready")
            return ; The updater owns backup lifetime until readiness/observation succeeds.
    PreviousCleanupPath := A_ScriptFullPath . ".previous"
    if (!FileExist(PreviousCleanupPath) || InStr(FileExist(PreviousCleanupPath), "D"))
        return
    FileGetTime, PreviousCleanupStamp, %PreviousCleanupPath%, M
    FileGetSize, PreviousCleanupSize, %PreviousCleanupPath%
    PreviousCleanupAttempts := 0
    SetTimer, CleanupPreviousBackup, -60000
}

CleanupPreviousBackup:
    if (!StartupHotkeysOK)
        return
    if (!FileExist(PreviousCleanupPath))
        return
    FileGetTime, CleanupStamp, %PreviousCleanupPath%, M
    FileGetSize, CleanupSize, %PreviousCleanupPath%
    if (CleanupStamp != PreviousCleanupStamp || CleanupSize != PreviousCleanupSize)
        return ; Never remove a replacement backup created since this startup.
    FileDelete, %PreviousCleanupPath%
    PreviousCleanupAttempts += 1
    if (ErrorLevel && PreviousCleanupAttempts < 3)
        SetTimer, CleanupPreviousBackup, -60000
return
