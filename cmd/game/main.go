// 演练版主程序：零外部依赖的 Windows 小程序。
// 只调用 user32!MessageBoxW，用来验证「编译 → 打包 → 安装 → 启动」整条链路。
// 换成真正的 Ebitengine 游戏时替换本文件即可，构建与发版脚本不用改。
package main

import (
	"syscall"
	"unsafe"
)

const appVersion = "0.1.0"

func main() {
	user32 := syscall.NewLazyDLL("user32.dll")
	messageBox := user32.NewProc("MessageBoxW")

	title, _ := syscall.UTF16PtrFromString("潮汐灯塔 · 发版演练")
	text, _ := syscall.UTF16PtrFromString(
		"LanternTide v" + appVersion + "\r\n\r\n" +
			"这是用来跑通 Windows 安装包发版链路的最小程序。\r\n" +
			"看到这个窗口，说明编译、打包、安装、启动四步都通了。")

	// MB_OK | MB_ICONINFORMATION = 0x40；不弹控制台靠 go build 的 -H=windowsgui
	messageBox.Call(
		0,
		uintptr(unsafe.Pointer(text)),
		uintptr(unsafe.Pointer(title)),
		0x40,
	)
}
