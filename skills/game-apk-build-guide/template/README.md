# 模板代码目录

本目录存放可复用的 Gradle 脚本、XML 片段和代码模板。

## 目录说明

| 模板 | 说明 |
|------|------|
| `gradle/` | Gradle 构建脚本片段（如 stableIds 修复、依赖配置） |
| `xml/` | Android XML 模板（如 AndroidManifest 片段、public.xml、attrs.xml） |
| `java/` | Java 代码模板（如代理 Activity、SDK 工具类） |

## 使用方式

直接复制粘贴对应模板到项目的对应位置，按注释修改占位符。

## 各模板要点

### `xml/public.xml`

FakerAndroid 项目**必须**提供的资源 ID 映射文件。包含项目实际使用的资源条目（包 ID `0x7f` + 类型码 + 序号）。

- 缺失或为空 → `AAPT: error: failed reading stable ID file` → 构建失败
- 完整资源 ID 编码表与诊断 SOP 见主 SKILL 文档「6.5 资源 ID 映射 (public.xml)」
- 配套 Gradle hook 见 `../tools/gradle-stableids-fix.gradle`（会自动注入 placeholder 条目）

### `gradle/desugaring-config.gradle`

启用 Java 8+ API desugaring 的最小配置片段（minSdk < 26 时必需）。

### `gradle/honor-ads-dependency.gradle`

荣耀广告 SDK 选型示例（`com.hihonor.mcs:ads-lite:1.0.40.300` 等可用版本）。

### `java/ProxySplashActivity.java`

代理 Splash Activity 模板（用于插入自定义启动逻辑）。

### `xml/AndroidManifest-activity.xml`

`AndroidManifest.xml` 中常用 Activity 声明片段（LAUNCHER intent-filter 等）。