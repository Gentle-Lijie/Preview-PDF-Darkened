# Preview-PDF-Darkened

[English README](README.md)

基于 [Ammonia](https://github.com/CoreBedtime/ammonia) 的轻量级 macOS **预览（Preview.app）** Tweak（已在 macOS 15 Sequoia 上验证），无需安装第三方 PDF 阅读器即可为预览加上**原生 2x Retina 清晰度**的 PDF 深色模式。

## 特性

- **原生 2x Retina 清晰度**：绕开 AppKit `NSView.contentFilters` 会强制 1x 离屏栅格化变糊的限制，直接在 `PDFView` 上方用双层 GPU 混合模式渲染。
- **自定义深灰底 + 纯白字**：默认采用 `#181917` 深灰纸底配 `#FFFFFF` 纯白文字（`CIDifferenceBlendMode` + `CIScreenBlendMode`），字体边缘抗锯齿平滑锐利。
- **跟随系统自动切换**：通过 KVO 监听 `NSApp.effectiveAppearance`，系统切换浅色/深色模式时所有已打开的 PDF 实时同步。
- **菜单栏与快捷键**：在「显示」菜单添加 **Dark Mode for PDF**（`⌘⇧D`）与 **Follow System Appearance**。
- **零交互干扰**：叠加层通过 `hitTest:` 完全穿透点击、划词、批注、滚动，并用 Auto Layout 四边约束紧贴 `PDFView`，拖拽窗口和开关侧边栏不露白边。
- **精准白名单注入**：附带 `.whitelist` 文件，仅注入 `/Preview.app/Contents/MacOS/Preview`，不影响其他应用。

## 前置要求

- 已关闭 **SIP**（恢复模式下执行 `csrutil disable`）
- 已安装 [Ammonia](https://github.com/CoreBedtime/ammonia)（目录 `/var/ammonia/core/tweaks/`）
- **Apple Silicon 机型**需开启 `arm64e` ABI 并重启电脑：
  ```bash
  sudo nvram boot-args="-arm64e_preview_abi"
  ```
- 已安装 Xcode Command Line Tools（`xcode-select --install`）

## 快速安装

```bash
git clone https://github.com/Gentle-Lijie/Preview-PDF-Darkened.git
cd Preview-PDF-Darkened
make install
```

重新打开「预览」即可生效，仓库内附带 `dark_mode_pdf_test_suite.pdf` 可直接用来测试各类边界场景。

## 使用说明

- **自动跟随系统**：默认勾选 `显示 → Follow System Appearance`，随系统外观实时切换。
- **临时手动开关**：随时按 **`⌘ + ⇧ + D`**（或点击 `显示 → Dark Mode for PDF`）切换原色/深色，适合遇到原生深色幻灯片或照片时临时查看原图。

## 自定义底色

默认底色为 `#181917`。如需修改，编辑 `PreviewDarkPDF.m` 中的 `tintOverlay.fillColor` 后重新执行 `make install` 即可：

```objc
tintOverlay.fillColor = [NSColor colorWithSRGBRed:(0x18 / 255.0)
                                            green:(0x19 / 255.0)
                                             blue:(0x17 / 255.0)
                                            alpha:1.0];
```

## 卸载

```bash
make uninstall
```

## 许可协议

MIT
