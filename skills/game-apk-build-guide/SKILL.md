---
name: game-apk-build-guide
description: FakerAndroid + Unity IL2CPP 游戏的 APK 构建、打包、调试和崩溃/错误排查知识库。每次遇到新的报错并解决后，将经验追加到本 SKILL 的「错误处理记录」章节。
version: 2.4.0
last-updated: 2026-07-10
tags: [fakerandroid, unity, il2cpp, android, gradle, apk, debugging, honor-adsdk, desugaring, stable-ids, aapt2]
---

# Game APK Build Guide — 错误处理知识库

> **版本**: 2.4.0
> **迭代历史**:
>   - v1.0.0 — 初始版本：基础项目结构 + 4 条错误记录
>   - v2.0.0 — 本次迭代（2026-06-26）：
>     - 新增 记录 #8 (AdSlot.Builder NoClassDefFoundError)
>     - 新增 记录 #9 (Unity 层非致命警告)
>     - 新增 tools/reference/template 三级目录
>     - 提炼核心原则和调试 SOP
>   - v2.3.0 — 本次迭代（2026-07-08）：
>     - 新增 记录 #18 (DesugarTimeZone NoClassDefFoundError)
>     - 新增 记录 #19 (签名不匹配安装失败)
>     - 新增 coreLibraryDesugaring 解决方案
>     - 新增 6.3 Java 8+ API Desugaring 配置章节
>     - 新增 template/gradle/desugaring-config.gradle 模板
>     - 更新 调试 SOP 添加签名不匹配处理
>   - v2.4.0 — 本次迭代（2026-07-10）：
>     - 新增 记录 #20 (空 public.xml 致 AAPT2 failed reading stable ID file)
>     - 纠正 v2.0.0 中「补充记录: public.xml 警告」的不准确说法（实为致命构建失败）
>     - 新增 6.5 资源 ID 映射 (public.xml) 章节，含 AAPT2 类型码表 + forcedPackageId 说明
>     - 新增 关键字 `failed reading stable ID file` / `public.txt` / `apktool.yml forcedPackageId`
>     - 新增 模式识别：「空 public.xml → AAPT2 failed reading stable ID file」「build cache 中毒（缓存空产物）」
>     - 重写 `template/xml/public.xml` 为含真实 `<public>` 条目的示例
>     - 重写 `tools/gradle-stableids-fix.gradle`：旧的「创建空文件」方案已被证明仍会失败（空文件 AAPT2 拒读），改为「空 public.xml 时注入 placeholder 条目」方案
>     - 更新 Agent 接力文档：新增 Whos_Your_Daddy 项目 latest_fix

---

## 一、核心原则

### 原则 1: 先捕获再分析
```
adb logcat -v time | grep "FATAL EXCEPTION\|AndroidRuntime\|am_crash"
```
- 不要猜测崩溃原因，先抓日志
- 区分三大类错误：构建错误 / 运行时 Java 崩溃 / Native 无声崩溃
- 用 `adb shell am start -n` 绕过 LAUNCHER 直接启动 Activit y 进行隔离测试

### 原则 2: 依赖验证先行
```
curl -sL -o /dev/null -w "%{http_code}" <pom-url>
# 200=可用 | 404=不存在 | 301/302=可能需要认证
```
- Maven 仓库的 Jar/AAR 依赖必须验证远端是否存在
- Gradle 依赖解析成功 ≠ AAR 文件实际下载成功（元数据和文件分离）
- 构建后用 `unzip -l apk | grep 类名` 确认类是否打包进 APK

### 原则 3: 隔离分层排查
```
应用层 → SDK 层 → FakerAndroid 层 → Unity/IL2CPP 层 → Native 层
```
- 从调用栈最顶层开始，逐层向下排查
- 能用 adb 直接启动的不要依赖桌面图标
- 能用 `ps | grep` 确认进程存活的不要只看表面现象

### 原则 4: 修复后必须验证
- 构建通过 ≠ 运行正常
- 安装成功 ≠ 无闪退
- 必须用 `adb logcat` 确认无 `FATAL EXCEPTION`
- 必须用 `adb shell ps | grep 包名` 确认进程存活

---

## 二、场景快照（本次调试上下文 v2.4.0）

| 维度 | 值 |
|------|-----|
| **项目** | WangPaiDaGongRen (王牌打工人) |
| **包名** | `com.jccx.ngqsgab.honor` |
| **构建环境** | Java 11 + Gradle 7.5.1 + AGP 7.4.2 |
| **ASPlugin** | `com.hihonor.mcs:asplugin:2.0.1.300` (兼容 AGP 7.4.2) |

### 最新修复记录 (Whos_Your_Daddy 项目)

| 维度 | 值 |
|------|-----|
| **项目** | Whos_Your_Daddy |
| **包名** | `com.am.grow.garden.horizons` |
| **构建环境** | Java 8 (1.8.0_151) + Gradle 6.5.1 + FakerAndroid AGP 1.0.38 |
| **问题** | AAPT2 `failed reading stable ID file`（public.xml 缺失/为空） |
| **修复** | 在 `app/src/main/res/values/public.xml` 中填入项目实际资源的 `<public>` 条目，并清理 build cache 中毒的 stableIdsRelease 产物 |

### 上次修复记录 (BirdFriends 项目)

| 维度 | 值 |
|------|-----|
| **项目** | BirdFriends |
| **包名** | `com.neongame.petfriends` |
| **构建环境** | Gradle + AGP (compileSdkVersion 30) |
| **问题** | DesugarTimeZone NoClassDefFoundError |
| **修复** | 添加 coreLibraryDesugaring 依赖 |

### 问题链

```
问题 #1: 构建工具链三向冲突 (Java 8 + AGP 7.4.2 + asplugin→AGP 3.3.0)
  → 修复: 升级 JDK 8→11, buildscript 同时声明 AGP 7.4.2 + asplugin
  ↓
问题 #2: NDK 版本不匹配
  → 修复: ndkVersion "21.1.6352462"
  ↓
问题 #3: useLegacyPackaging 警告
  → 修复: jniLibs.useLegacyPackaging = true
```

### BirdFriends 问题链

```
问题 #1: 签名不匹配安装失败 (INSTALL_FAILED_UPDATE_INCOMPATIBLE)
  → 修复: adb uninstall 卸载旧版本后重新安装
  ↓
问题 #2: DesugarTimeZone NoClassDefFoundError
  → 修复: 添加 coreLibraryDesugaring 依赖并启用 coreLibraryDesugaringEnabled
```

---

## 三、调试 SOP（标准操作流程）

当遇到「应用闪退」问题时，按此顺序排查：

### Phase 1: 建立控制通道
```bash
# 1. 确认设备连接
adb devices

# 2. 清空旧日志
adb logcat -c

# 3. 启动应用（绕过 LAUNCHER）
adb shell am start -n <包名>/<完整Activity类名>

# 4. 抓取崩溃日志
adb logcat -v time -d | grep -A 30 "FATAL EXCEPTION"
```

### Phase 2: 等待足够长的时间
```bash
# ⚠️ 不要只看前 5 秒！SDK 初始化可能在启动后 20-30 秒才触发崩溃
# 建议等待 30-60 秒后再检查崩溃日志
sleep 30 && adb logcat -d -b crash
adb shell ps | grep <包名>  # 进程存活 = 无 Java 层崩溃
adb logcat -d -s xNative:FakerAndroid:V Unity:V  # FakerAndroid 和 Unity 日志
```

### Phase 3: 定位根因
```bash
# 检查依赖来源
# 对于 NoClassDefFoundError:
#   1. 确认 Gradle 依赖声明
#   2. 验证远程仓库可用性 (curl)
#   3. 检查 APK 内是否包含该类 (unzip + grep)

# 对于 Resources$NotFoundException:
#   1. 检查 res/ 目录结构完整性
#   2. 反编译调用类确认引用的资源 ID

# 对于 Native 无声崩溃:
#   1. 检查 logcat xNative tag
#   2. 检查 tombstone 文件
#   3. 注释 sensitiveOptions 测试
```

### Phase 4: 修复验证
```bash
./gradlew clean assembleDebug

# 如果遇到 INSTALL_FAILED_UPDATE_INCOMPATIBLE，先卸载旧版本
adb uninstall <包名>  # 签名不匹配时必须先卸载

adb install -r app/build/outputs/apk/debug/app-debug.apk
# 重复 Phase 1-2 确认修复
```

---

## 四、核心知识提炼

### 关键字速查

| 关键字 | 含义 | 出现场景 |
|--------|------|----------|
| **NoClassDefFoundError** | 运行时类缺失 | 依赖未下载/被移除/版本不匹配 |
| **Resources$NotFoundException** | 资源 ID 不存在 | layout 目录缺失 / 资源表被破坏 |
| **StableIds / public.xml** | FakerAndroid 资源 ID 映射 | 构建时 stableIds 任务 |
| **public.txt / failed reading stable ID file** | AAPT2 `--stable-ids` 输入文件 | public.xml 为空/缺失 → 空 public.txt → AAPT2 拒读 |
| **apktool.yml forcedPackageId** | apktool 反编译产物中资源包 ID | 决定 public.xml 中 `<public>` id 的 0x7f 字节 |
| **AdSlot.Builder** | 荣耀广告 SDK 广告位构建器 | YS SDK 初始化时反射调用 |
| **mergeDexRelease** | DEX 合并阶段 | smali 与 Gradle 依赖重复 |
| **sensitiveOptions** | FakerAndroid 代码保护 | Release 构建的 dex 隐藏 |
| **collapsePackage** | FakerAndroid 包隐藏 | 同上 |
| **MODULE attribute** | Java 9+ class 文件属性 | JDK 8 javac 类型注解处理崩溃 |
| **desugaring ASM** | D8/DX 脱糖的字节码解析库 | AGP 3.3.x ASM 6.x 无法解析加固 class |
| **queries element** | Android 11 包可见性声明 | AGP 3.x manifest merger 不支持 |
| **ndkVersion** | 指定 NDK 版本 | AGP 默认 NDK 版本与本地不匹配 |
| **DesugarTimeZone** | Java 8+ 时区 API desugaring | 未启用 coreLibraryDesugaring 导致崩溃 |
| **coreLibraryDesugaring** | Java 8+ API 兼容性库 | minSdk < 26 时使用 Java 8+ API 必需 |
| **INSTALL_FAILED_UPDATE_INCOMPATIBLE** | 签名不匹配安装失败 | 设备上已有不同签名的同包名应用 |

### 模式识别

| 模式 | 规律 | 应对 |
|------|------|------|
| **类找不到闪退** | 调用链末尾必有 `ClassNotFoundException` 或 `NoClassDefFoundError` | 从调用栈最下层找缺失类，回溯到依赖声明 |
| **延迟闪退** | SplashActivity 正常，但 ~27 秒后在 AliceActivity/FakerActivity 初始化 SDK 时才崩溃 | 启动后等待 30-60 秒再检查日志，不要只看前 5 秒 |
| **资源找不到闪退** | 调用链经过 `setContentView` 或 `Resources.getLayout` | 检查 res/layout/ 目录或 resources.arsc |
| **无声无日志崩溃** | 进程直接消失，无 Java 层异常 | 检查 tombstone，大概率 Native 层问题 |
| **卡死而非崩溃** | 进程存活但 UI 卡住 | 广告 SDK 回调丢失，添加超时机制 |
| **构建成功但运行闪退** | Gradle 静默失败（依赖未下载） | 用 unzip/curl 验证 APK 内容和依赖可用性 |
| **Java 8+ API 崩溃** | `NoClassDefFoundError: j$/util/Desugar*` | 添加 coreLibraryDesugaring 依赖并启用 |
| **签名不匹配安装失败** | `INSTALL_FAILED_UPDATE_INCOMPATIBLE` | 先 adb uninstall 卸载旧版本再安装 |
| **AAPT2 stable ID 读取失败** | `processXxxResources` 报 `failed reading stable ID file`，且 `build/intermediates/stableids/<variant>/out/public.txt` 为 0 字节 | public.xml 为空/不存在 → 填入项目实际资源条目；并检查 build cache 中是否有空产物缓存 |
| **Build cache 中毒** | 修复 source 后任务仍显示 `FROM-CACHE`，输出未更新 | 删除 `~/.gradle/caches/build-cache-1/<key>` 或使用 `--rerun-tasks --no-build-cache` |

### 关键工具链

```bash
# 构建验证三件套
aapt dump badging app-debug.apk          # 验证包名、Activity、权限
unzip -l app-debug.apk | grep "\.dex"    # 查看 DEX 文件列表
unzip -p app-debug.apk classes.dex | grep -a -c "关键类名"  # 检查类是否存在

# 依赖验证
curl -sL -o /dev/null -w "%{http_code}" <pom-url>  # 验证远端 POM
./gradlew :app:dependencies --configuration debugCompileClasspath  # 查看依赖树

# 运行时诊断
adb logcat -v time | grep -E "FATAL|am_crash|NoClassDef"  # 崩溃监控
adb shell ps | grep <包名>                                 # 进程存活监控
```

---

## 五、项目结构概述

```
game-app/
├── build.gradle                  ← 顶层构建配置
├── settings.gradle
├── my.keystore.jks               ← 签名文件
├── gradle.properties
├── app/
│   ├── build.gradle              ← 应用构建配置（依赖、签名、sensitiveOptions）
│   ├── javaScaffoding/           ← FakerAndroid 预编译字节码 (classes.all.dex.jar)
│   │   └── classes.all.dex.jar   ← 包含所有广告 SDK / 渠道 SDK 的编译后 dex
│   ├── libs/                     ← 手动添加的 .jar / .aar 依赖
│   ├── src/main/
│   │   ├── AndroidManifest.xml   ← 组件注册 + 权限声明
│   │   ├── assets/               ← Unity 游戏资源 + 广告 SDK 静态文件
│   │   │   └── bin/              ← Unity 游戏数据 (Data/Managed, 不可删除)
│   │   ├── cpp/                  ← FakerAndroid C++ Hook 代码
│   │   │   ├── native-lib.cpp    ← 广告/游戏逻辑 Hook (fakeCpp)
│   │   │   └── Il2cpp-Scaffolding-ARM64/  ← IL2CPP 函数签名
│   │   ├── jniLibs/arm64-v8a/   ← Native .so 库 (Unity IL2CPP)
│   │   ├── java/                 ← 应用 Java 源码 (FakerAndroid 壳)
│   │   │   ├── com/fakerandroid/boot/  ← App.java, FakerActivity.java
│   │   │   └── com/android/common/     ← SDKUtils.java
│   │   ├── res/                  ← 资源文件
│   │   │   ├── values/           ← public.xml, strings.xml, styles.xml
│   │   │   └── xml/              ← 安全配置等
│   │   ├── smali/                ← Smali 补丁代码（FakerAndroid 生成）
│   │   └── ...
│   └── ...
```

---

## 六、关键技术点

### 6.1 FakerAndroid 关键机制

| 机制 | 说明 | 注意事项 |
|------|------|----------|
| `fakeDex()` | 运行时加载原始游戏 DEX | 需要 `javaScaffoding/classes.all.dex.jar` |
| `fakeApp()` | 初始化 IL2CPP Hook | 需要 `native-lib.cpp` |
| `sensitiveOptions` | 构建时隐藏 dex 到 assets | 仅 Release 生效，可注释测试 |
| `stableIds*` | 生成稳定资源 ID 映射 | 需要 `res/values/public.xml` 且**必须包含至少一个 `<public>` 条目**（空文件仍会致 AAPT2 失败）。详见 6.5 节 |
| `smali2dex*` | smali 编译为 dex | smali 与 Gradle 依赖可能重复 |

### 6.2 依赖冲突识别

| 冲突来源 | 特征 | 解决方案 |
|----------|------|----------|
| smali 与 Gradle 依赖 | `Type X is defined multiple times` | 在 smali2dex 前删除冲突 smali |
| public.xml + AAR | `AAPT: duplicate value for resource` | 移除 public.xml 中的 `type="attr"` |
| public.xml 缺失/为空 | `AAPT: error: failed reading stable ID file` | 填入项目实际资源的 `<public>` 条目（不能是空文件），同时清理缓存中毒产物 |
| Support 库与 AndroidX | `ClassNotFoundException: Failed resolution of` | 统一使用 AndroidX |

### 6.3 Java 8+ API Desugaring 配置

当项目使用 Java 8+ API（如 `java.util.Time`、`java.util.stream`）且 `minSdkVersion < 26` 时，必须启用 desugaring：

```groovy
android {
    compileOptions {
        coreLibraryDesugaringEnabled true
        sourceCompatibility JavaVersion.VERSION_1_8
        targetCompatibility JavaVersion.VERSION_1_8
    }
}

dependencies {
    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:1.1.5'
}
```

**常见触发场景**：
- Google Firebase/Analytics 数据传输库
- 使用 `java.time` API 的第三方库
- 使用 Java 8 集合方法（如 `List.of()`）的代码

**诊断方法**：
```bash
# 检查崩溃日志中是否有 j$ 开头的类缺失
adb logcat -b crash -d | grep "j\$"
```

### 6.4 荣耀广告 SDK 版本选型

| 包名 | 版本示例 | 仓库状态 | 适用场景 |
|------|----------|----------|----------|
| `com.hihonor.mcs:ads-lite` | 1.0.33.300 / 1.0.40.300 | ✅ 可用 (200) | YS 渠道 SDK 旧版 |
| `com.hihonor.mcs.lite:ads-lite` | 16.0.7.300 | ❌ 不存在 (404) | 不可用 |
| `com.hihonor.mcs:ads-tools` | 1.0.33.300 / 1.0.40.300 | ✅ 可用 (200) | ads-lite 配套 |

### 6.5 资源 ID 映射 (public.xml) — FakerAndroid 必备

FakerAndroid 插件 (`com.fakerandroid.tools.build:gradle`) 会在构建时生成 `<stableIdFile>/public.txt` 并通过 `aaptOptions.additionalParameters(['--stable-ids', '<path>'])` 传递给 AAPT2，以让变体打包出来的资源 ID 与原 APK 一致。这样原始 APK 中的 smali 代码引用的 `R.string.app_name` 等常量在重新打包后依然有效。

#### 插件工作流（反编译 `com.fakerandroid.tools.build:gradle:1.0.38`）

1. `GenerateStableIdsTask$CreationAction.configure(task)`：
   - 从 `android.sourceSets.main.res.srcDirs` 取出第一个 res 目录
   - 构造 `<res>/values/public.xml` 作为 `publicXmlSource` 传给任务
2. `GenerateStableIdsTask.doTaskAction()`：
   - 调用 `StableIdUtlis.xml2AaptArg(applicationId, publicXmlSource, stableIdFile/public.txt)`
   - 用 Groovy `XmlParser` 遍历 `<public>` 子节点，按格式 `package:type/name=id` 写入 `public.txt`
   - **若 public.xml 为空 / 不存在，写出的 public.txt 为 0 字节**
3. `ConfigStableIdsTask$CreationAction.configure(task)`：
   - 取 STABLEIDS 产物路径，拼成 `<dir>/public.txt` 绝对路径
   - 调用 `aaptOptions.additionalParameters(['--stable-ids', absolutePath])`

#### 为什么「空 public.xml」会崩溃

AAPT2 的 `--stable-ids` 参数要求输入文件至少含一条格式合法的 `package:type/name=id` 行。空文件 → `failed reading stable ID file` → `processXxxResources` 失败 → **整个变体构建崩溃**（不是警告）。

#### public.xml 格式

```xml
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <public type="string"  name="app_name" id="0x7f070000" />
    <public type="layout"  name="layout_unity_splash" id="0x7f050000" />
    <public type="mipmap"  name="app_icon" id="0x7f030000" />
</resources>
```

#### 资源 ID 编码（包 ID 0x7f + 类型码 + 序号）

| 字节 | 含义 |
|------|------|
| `0x7f` | 应用资源包 ID（来自 `apktool.yml` 的 `forcedPackageId: '127'`） |
| Type | 资源类型码，见下表 |
| `0xXXXX` | 该类型下的索引 |

AAPT2 内置类型码（从 `frameworks/base/include/androidfw/ResourceTypes.h`）：

| Type | 值 | Type | 值 | Type | 值 |
|------|----|------|----|------|----|
| `attr` | 0x01 | `drawable` | 0x02 | `mipmap` | 0x03 |
| `id` | 0x04 | `layout` | 0x05 | `raw` | 0x06 |
| `string` | 0x07 | `style` | 0x08 | `integer` | 0x09 |
| `dimen` | 0x0a | `color` | 0x0b | `bool` | 0x0c |
| `array` | 0x0e | `anim` | 0x11 | `xml` | 0x12 |

举例：`app_name`（string）→ `0x7f 07 0000` = `0x7f070000`；`app_icon`（mipmap）→ `0x7f030000`。

> 实际可使用的 ID 起始点无需与原始 APK 一致——只要 `package:type/name` 三元组稳定且不冲突即可。FakerAndroid 要求“稳定”是为了让原始 smali 中的 `const v0, 0x7f070000`（如 `R.string.app_name`）依旧能解析。如果原 APK 的 `R.string.app_name` 是 `0x7f0c0001`，则需要在 public.xml 中保持一致。

#### 诊断与修复 SOP

```bash
# 1. 查看报错的 stableIds 产物路径
grep -E "stable.*\.txt|public\.txt" build.log

# 2. 检查产物是否为空（0 字节 = public.xml 为空/缺失）
ls -la app/build/intermediates/stableids/<variant>/out/public.txt
cat  app/build/intermediates/stableids/<variant>/out/public.txt

# 3. 若产物为空，先填好 public.xml，再强制重跑稳定 ID 任务
./gradlew :app:stableIdsDebug :app:stableIdsRelease --rerun-tasks --no-build-cache

# 4. 若产物仍为空，检查 build cache 中是否有空产物被缓存
ls ~/.gradle/caches/build-cache-1/ | head    # 找到疑似 key 后用 gzip+tar 查看内容
```

#### Build Cache 中毒陷阱

Gradle 的 build-cache 会把 `stableIdsXxx` 任务的输出物（包括 0 字节 public.txt）当作有效产物缓存下来。后续构建会从缓存恢复空产物，且**不会触发 public.xml 重新读取**。表现为「明明填了 public.xml，重新构建还是空」。

**解决方案**：

```bash
# 方案 A：单任务跳过缓存
./gradlew :app:stableIdsDebug --rerun-tasks --no-build-cache

# 方案 B：定位中毒缓存条目并删除
gunzip -c ~/.gradle/caches/build-cache-1/<sha1> | tar -tf - | grep -i public
# 确认含 stableIdFile 但里面是 0 字节后删除该 sha1 文件
```

#### 参考资料

- 完整可用的 public.xml 示例见 `template/xml/public.xml`
- Gradle hook 脚本（注入 placeholder 条目）见 `tools/gradle-stableids-fix.gradle`

---

## 七、Agent 接力文档

> 本 SKILL 支持多 Agent 接力调试。以下文档帮助新 Agent 快速了解当前状态。

### 当前状态卡片

```yaml
version: 2.4.0
project: WangPaiDaGongRen (王牌打工人)
status: ✅ 构建成功 (Java 11 + Gradle 7.5.1 + AGP 7.4.2)
last_session: 2026-07-08
package: com.jccx.ngqsgab.honor
env:
  java: 11.0.30 (OpenJDK)
  gradle: 7.5.1
  agp: 7.4.2
  asplugin: 2.0.1.300
  ndk: 21.1.6352462
  compileSdk: 31
  targetSdk: 28

latest_fix:
  project: Whos_Your_Daddy
  package: com.am.grow.garden.horizons
  issue: AAPT2 failed reading stable ID file (public.xml 缺失)
  fix: 在 res/values/public.xml 中填入项目实际资源的 <public> 条目；清理 build-cache-1 中缓存的空 public.txt
  files_changed: [app/src/main/res/values/public.xml]

prev_fixes:
  - project: BirdFriends
    package: com.neongame.petfriends
    issue: DesugarTimeZone NoClassDefFoundError
    fix: 添加 coreLibraryDesugaring 依赖并启用 coreLibraryDesugaringEnabled
    files_changed: [app/build.gradle]
  - project: WangPaiDaGongRen
    issue: 构建工具链三向冲突 (Java 8 + AGP 7.4.2 + asplugin→AGP 3.3.0)
    fix: JDK 8→11, buildscript 同时声明 AGP 7.4.2 + asplugin
    files_changed: [build.gradle, gradle.properties]
  - project: WangPaiDaGongRen
    issue: NDK 版本不匹配
    fix: ndkVersion "21.1.6352462"
    files_changed: [app/build.gradle]
```

### 上手命令速查

```bash
# 构建 (WangPaiDaGongRen)
cd WangPaiDaGongRen
./gradlew clean assembleDebug

# 构建 (Whos_Your_Daddy)
cd Whos_Your_Daddy
./gradlew clean assembleDebug assembleRelease

# 若遇 "failed reading stable ID file" 但 public.xml 已填好，清理缓存
./gradlew :app:stableIdsDebug :app:stableIdsRelease --rerun-tasks --no-build-cache

# 安装 (通用)
adb uninstall <包名>  # 签名不匹配时先卸载
adb install -r app/build/outputs/apk/debug/app-debug.apk

# 启动测试 (WangPaiDaGongRen)
adb shell am start -n com.jccx.ngqsgab.honor/com.sdk.GameMainActivity

# 启动测试 (Whos_Your_Daddy)
adb shell am start -n com.am.grow.garden.horizons/com.android.boot.MainActivity

# 启动测试 (BirdFriends)
adb shell am start -n com.neongame.petfriends/.MainActivity

# 崩溃监控
adb logcat -v time -d | grep -A 30 "FATAL EXCEPTION"

# 进程存活确认
adb shell ps | grep <包名>

# Desugaring 问题诊断
adb logcat -b crash -d | grep "j\$"

# stable ID 产物诊断
ls -la app/build/intermediates/stableids/<variant>/out/public.txt
```

---

## 八、错误处理记录

> 所有历史错误按时间倒序排列。每次遇到新错误，按模板追加到「未来错误记录」上方。

---

### 记录 #20: AAPT2 failed reading stable ID file — public.xml 缺失/为空

**日期**: 2026-07-10
**来源**: 构建日志（`./gradlew assembleDebug`）
**严重程度**: 致命（构建失败，APK 无法生成）

#### 错误日志

```
FAILURE: Build failed with an exception.

* What went wrong:
Execution failed for task ':app:processDebugResources'.
> A failure occurred while executing com.android.build.gradle.internal.tasks.Workers$ActionFacade
   > Android resource linking failed
     AAPT: D:\workspace\projects\Whos_Your_Daddy\app\build\intermediates\stableids\debug\out\public.txt: error: failed reading stable ID file.
```

#### 触发场景

首次构建使用 FakerAndroid + Smali 模式的 Android 项目（如 Whos_Your_Daddy），项目根目录存在 `app/src/main/apktool.yml`（说明这是从原 APK 反编译出来的），但 `app/src/main/res/values/public.xml` **不存在**。

#### 根因分析

| 因素 | 分析 |
|------|------|
| 直接原因 | AAPT2 以 `--stable-ids <path>` 参数读取 public.txt，但产物文件为 0 字节，格式不合法 |
| 调用链 | `GenerateStableIdsTask` → `StableIdUtlis.xml2AaptArg()` → 写入 public.txt（空）→ `ConfigStableIdsTask` 注入 `--stable-ids` → AAPT2 link → 报“failed reading stable ID file” |
| 根因 1 | FakerAndroid 插件 (`com.fakerandroid.tools.build:gradle:1.0.38`) 期望读取 `<res>/values/public.xml`，文件不存在时任务跳过生成，产物为空 |
| 根因 2 | 即使 public.xml 存在但内容为空（`<resources></resources>`），`XmlParser` 遍历后零产出，public.txt 仍是 0 字节 |
| 根因 3 | Gradle build cache 可能将「空 public.txt」作为有效产物缓存，后续构建不再重新读取 public.xml（缓存中毒） |
| 常见环境 | 从 apktool 反编译产物重新打包、缺乏完整 public.xml 的 FakerAndroid 项目、apktool.yml 中 `forcedPackageId: '127'` 但未导出稳定 ID |

#### 解决方案

**Step 1**: 创建 `app/src/main/res/values/public.xml`，填入项目实际使用的资源条目（包 ID `0x7f`）：

```xml
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <public type="string" name="app_name" id="0x7f070000" />
    <public type="string" name="game_view_content_description" id="0x7f070001" />
    <public type="style" name="BaseUnityTheme" id="0x7f080000" />
    <public type="style" name="UnityThemeSelector" id="0x7f080001" />
    <public type="style" name="UnityThemeSelector.Translucent" id="0x7f080002" />
    <public type="style" name="CustomDialog" id="0x7f080003" />
    <public type="mipmap" name="app_icon" id="0x7f030000" />
    <public type="layout" name="layout_unity_splash" id="0x7f050000" />
</resources>
```

**Step 2**: 检查是否存在 build cache 中毒：

```bash
# 查看产物是否为空
ls -la app/build/intermediates/stableids/debug/out/public.txt
# 0 字节 = public.xml 未生效，或缓存命中了旧的空产物

# 强制重跑稳定 ID 任务且不走 build cache
./gradlew :app:stableIdsDebug :app:stableIdsRelease --rerun-tasks --no-build-cache

# 若产物仍为空，定位并删除 build-cache-1 中缓存的空产物
ls E:/Maven/Repository/caches/build-cache-1/   # Windows 环境下示例路径
# 或 ~/.gradle/caches/build-cache-1/          # Linux/macOS
# 查找含 stableIdFile 的缓存条目（用 gunzip + tar 解析），确认里面是空 public.txt 后删除
```

**Step 3**: 全量构建验证：

```bash
./gradlew clean assembleDebug assembleRelease
```

#### 验证方法

```bash
# 1. 产物不再为空
cat app/build/intermediates/stableids/debug/out/public.txt
# 应输出多条形如下面的行：
#   com.am.grow.garden.horizons:string/app_name=0x7f070000

# 2. APK 正常生成
ls -la app/build/outputs/apk/debug/app-debug.apk
aapt dump badging app/build/outputs/apk/debug/app-debug.apk | head -3

# 3. APK 内包含期望类
unzip -l app/build/outputs/apk/debug/app-debug.apk | grep -E "\.dex|\.so" | head -5
```

#### 补充说明：与 v2.0.0 补充记录的关系

v2.0.0 中的「补充记录: stableIdsDebug public.xml 未找到」**严重程度被标为“警告”是错误的**。空 public.xml 会致 public.txt 为 0 字节，进而使 AAPT2 拒绝读取、整变体构建崩溃。本次 (#20) 明确该错误为“致命构建失败”，并补充 ID 编码、缓存中毒、强制重跑命令等关键信息。

#### 相关文件

- `app/src/main/res/values/public.xml`（新增）
- `app/build/intermediates/stableids/<variant>/out/public.txt`（生成产物，验证用）
- `~/.gradle/caches/build-cache-1/<sha1>`（可能被中毒的缓存条目）
- `app/src/main/apktool.yml`（提供 `forcedPackageId: '127'` 供 ID 设计参考）

---

### 记录 #19: 签名不匹配安装失败 — INSTALL_FAILED_UPDATE_INCOMPATIBLE

**日期**: 2026-07-08
**来源**: adb install 命令输出
**严重程度**: 安装失败

#### 错误日志

```
adb.exe: failed to install app-debug.apk: Failure [INSTALL_FAILED_UPDATE_INCOMPATIBLE: 
Existing package com.neongame.petfriends signatures do not match newer version; ignoring!]
```

#### 触发场景

设备上已安装同包名但不同签名的应用（如之前用其他签名打包的版本），尝试覆盖安装新签名的APK时失败。

#### 根因分析

| 因素 | 分析 |
|------|------|
| 直接原因 | Android 系统要求同一包名的应用签名必须一致 |
| 影响 | 无法覆盖安装，必须先卸载旧版本 |
| 常见场景 | 切换签名文件、使用不同构建环境、FakerAndroid 项目重新打包 |

#### 解决方案

先卸载旧版本，再安装新版本：

```bash
# 1. 卸载旧版本
adb uninstall <包名>

# 2. 安装新版本
adb install -r app/build/outputs/apk/debug/app-debug.apk
```

#### 验证方法

```bash
# 安装成功后应显示 "Success"
adb install -r app-debug.apk
```

#### 相关文件

- 签名文件: `my.keystore.jks`

---

### 记录 #18: NoClassDefFoundError — j$.util.DesugarTimeZone (Java 8+ API Desugaring)

**日期**: 2026-07-08
**来源**: adb logcat 运行时崩溃日志
**严重程度**: 致命（应用启动后闪退）

#### 错误日志

```
FATAL EXCEPTION: pool-8-thread-1
Process: com.neongame.petfriends, PID: 28078
java.lang.NoClassDefFoundError: Failed resolution of: Lj$/util/DesugarTimeZone;
    at y8.d$a.<clinit>(JsonDataEncoderBuilder.java:13)
    at y8.d.<clinit>(JsonDataEncoderBuilder.java:21)
    at e6.b.<init>(CctTransportBackend.java:2)
    at com.google.android.datatransport.cct.CctBackendFactory.create(CctBackendFactory.java:15)
    at h6.h.a(MetadataBackendRegistry.java:44)
Caused by: java.lang.ClassNotFoundException: j$.util.DesugarTimeZone
    at dalvik.system.BaseDexClassLoader.findClass(BaseDexClassLoader.java:259)
```

#### 触发场景

应用启动后，Google 数据传输库（Firebase/Analytics 相关）在后台线程初始化时尝试使用 `java.util.TimeZone` 的 desugared 版本，但 APK 中未包含 desugaring 库。

#### 根因分析

| 因素 | 分析 |
|------|------|
| 直接原因 | Google 数据传输库依赖 Java 8+ 的 `java.util.TimeZone` API，需要 desugaring 支持 |
| 调用链 | `CctTransportBackend` → `JsonDataEncoderBuilder` → `DesugarTimeZone` |
| 根因 | 项目未启用 `coreLibraryDesugaring`，导致 Java 8+ API 在低版本 Android 上不可用 |
| 影响范围 | 所有使用 Java 8+ 时间/日期 API 的依赖库 |

#### 解决方案

在 `app/build.gradle` 中添加 desugaring 支持：

**Step 1**: 添加依赖
```groovy
dependencies {
    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:1.1.5'
    // 其他依赖...
}
```

**Step 2**: 启用 desugaring
```groovy
android {
    compileOptions {
        coreLibraryDesugaringEnabled true
        sourceCompatibility JavaVersion.VERSION_1_8
        targetCompatibility JavaVersion.VERSION_1_8
    }
}
```

**Step 3**: 重新构建并安装
```bash
./gradlew clean assembleDebug
adb uninstall <包名>  # 如签名变化需先卸载
adb install -r app/build/outputs/apk/debug/app-debug.apk
```

#### 验证方法

```bash
# 1. 启动应用
adb shell am start -n <包名>/<主Activity>

# 2. 等待 30 秒（后台线程初始化）
sleep 30

# 3. 检查进程是否存活
adb shell pidof <包名>

# 4. 检查无崩溃日志
adb logcat -b crash -d | grep "DesugarTimeZone"  # 应无输出
```

#### 相关文件

- `app/build.gradle`

---

### 记录 #17: AGP 7.x packagingOptions 兼容 — useLegacyPackaging 警告

**日期**: 2026-06-30
**来源**: 构建日志 (packageDebug)
**严重程度**: 警告→修复

#### 错误日志

```
PackagingOptions.jniLibs.useLegacyPackaging should be set to true
because android:extractNativeLibs is set to "true" in AndroidManifest.xml.
```

#### 解决方案

```groovy
packagingOptions {
    jniLibs {
        useLegacyPackaging = true
    }
}
```

#### 相关文件

- `app/build.gradle`

---

### 记录 #16: asplugin 与 AGP 7.4.2 兼容 — asplugin 检测不到 AGP

**日期**: 2026-06-30
**来源**: 构建日志 (配置阶段)
**严重程度**: 构建失败

#### 错误日志

```
No signature of method: com.hihonor.kitassistant.plugin.MCSProcess.IllegalStateException()
is applicable for argument types: (String) values:
[com.android.tools.build:gradle is no set in the build.gradle file]
```

#### 触发场景

使用 `plugins {}` 声明 AGP 7.4.2，`buildscript` 中只放 asplugin。asplugin 初始化时检测不到 AGP。

#### 根因分析

| 因素 | 分析 |
|------|------|
| 直接原因 | asplugin 要求在 `buildscript` classpath 中能找到 AGP |
| 根因 | `plugins {}` 块的 AGP 不会被 buildscript classpath 感知 |

#### 解决方案

在 `buildscript` 中**同时声明** AGP 和 asplugin：

```groovy
// build.gradle (root)
buildscript {
    dependencies {
        classpath 'com.android.tools.build:gradle:7.4.2'  // ← 必须加
        classpath 'com.hihonor.mcs:asplugin:2.0.1.300'
    }
}
plugins {
    id 'com.android.application' version '7.4.2' apply false
    id 'com.android.library' version '7.4.2' apply false
}
```

> asplugin POM 声明 `runtime` 依赖 AGP 3.3.0，Gradle 冲突解析自动选择 7.4.2。
> 实测 asplugin 2.0.1.300 兼容 AGP 7.4.2。

#### 验证方法

```bash
./gradlew clean assembleDebug  # 应 BUILD SUCCESSFUL
```

#### 相关文件

- `build.gradle` (root)
- `settings.gradle` (pluginManagement 需含 Honor Maven 仓库)

---

### 记录 #15: NDK 版本不匹配 — stripDebugDebugSymbols 失败

**日期**: 2026-06-30
**来源**: 构建日志
**严重程度**: 构建失败

#### 错误日志

```
No version of NDK matched the requested version 20.0.5594570.
Versions available locally: 21.1.6352462, 23.1.7779620, 28.2.13676358
```

#### 触发场景

AGP 3.6.4 默认请求 NDK 20.0.5594570，但本地只安装了 21.x/23.x/28.x。

#### 解决方案

在 `app/build.gradle` 的 `android` 块中显式指定本地 NDK 版本：

```groovy
android {
    ndkVersion "21.1.6352462"
    ...
}
```

#### 相关文件

- `app/build.gradle`

---

### 记录 #14: DEX Desugaring ASM 不兼容 — 加固/混淆的 class 文件导致 D8 崩溃

**日期**: 2026-06-30
**来源**: 构建日志 (transformClassesWithDexBuilderForDebug)
**严重程度**: 构建失败

#### 错误日志

```
java.lang.IllegalArgumentException
    at org.objectweb.asm.ClassReader.<init>(ClassReader.java:160)
    at com.android.builder.desugaring.DesugaringClassAnalyzer.analyze(DesugaringClassAnalyzer.java:152)
error processing .../game-2.0.19.301.aar .../classes.jar
```

#### 触发场景

AGP 3.3.2 内置的 ASM 库版本过旧，无法解析加固工具（Bangcle/SecNeo）生成的混淆 class 文件。

#### 根因分析

| 因素 | 分析 |
|------|------|
| 直接原因 | `game-2.0.19.301.aar` 中的 class 文件经过 Bangcle 加固，ASM 无法解析 |
| 影响范围 | 同时影响 `game-2.0.19.301.aar` 和 `android_gif_drawable_1.2.6.aar` |
| 根因 | AGP 3.3.2 的 ASM 6.x 无法处理加固后的字节码 |

#### 解决方案

升级 AGP 到 3.6.4（内置 ASM 7.x，D8 兼容性更好）：

```groovy
// build.gradle (root) buildscript dependencies
classpath 'com.android.tools.build:gradle:3.6.4'
```

#### 相关文件

- `build.gradle` (root)
- `app/libs/game-2.0.19.301.aar`
- `app/libs/android_gif_drawable_1.2.6.aar`

---

### 记录 #13: JDK 8 MODULE 属性编译错误 — annotationType() unrecognized Attribute name MODULE

**日期**: 2026-06-30
**来源**: 构建日志 (compileDebugJavaWithJavac)
**严重程度**: 构建失败

#### 错误日志

```
java.lang.AssertionError: annotationType(): unrecognized Attribute name MODULE
    at com.sun.tools.javac.code.TypeAnnotations.annotationType(TypeAnnotations.java:231)
    at com.sun.tools.javac.code.TypeAnnotations$TypeAnnotationPositions.visitVarDef(...)
```

#### 触发场景

使用 JDK 8 编译时，classpath 中的某些依赖库 class 文件包含 Java 9+ 的 MODULE 属性，JDK 8 的 javac 在类型注解处理时崩溃。

#### 根因分析

| 因素 | 分析 |
|------|------|
| 直接原因 | 依赖 JAR 使用 JDK 9+ 编译，class 文件含 MODULE 属性 (0x0019) |
| 根因 | JDK 8 的 javac 不支持 class 文件中的 MODULE 属性 |

#### 解决方案

在 `gradle.properties` 中指定 JDK 11：

```properties
org.gradle.java.home=E:/software/jvms/store/11.0.30
```

> ⚠️ JDK 11 需要配合 AGP 3.6+ 使用，否则 DEX 步骤的 ASM 会不兼容。

#### 相关文件

- `gradle.properties`

---

### 记录 #12: AGP API 方法名变更 — compileSdk/minSdk/targetSdk vs compileSdkVersion

**日期**: 2026-06-30
**来源**: 构建日志
**严重程度**: 构建失败

#### 错误日志

```
Could not find method compileSdk() for arguments [28] on object of type BaseAppModuleExtension.
Could not find method minSdk() for arguments [24] on DefaultConfig.
```

#### 触发场景

AGP 降级到 3.x 后，原 AGP 7.x 的 DSL 语法 `compileSdk`/`minSdk`/`targetSdk` 不兼容。

#### 解决方案

AGP 3.x 使用完整方法名：

```groovy
// AGP 7.x → AGP 3.x
compileSdk 31    → compileSdkVersion 31
minSdk 24        → minSdkVersion 24
targetSdk 30     → targetSdkVersion 30
```

#### 相关文件

- `app/build.gradle`

---

### 记录 #11: AAR manifest `<queries>` 元素不兼容 AGP 3.x

**日期**: 2026-06-30
**来源**: 构建日志 (processDebugManifest)
**严重程度**: 构建失败

#### 错误日志

```
Missing 'package' key attribute on element package at [game-2.0.19.301.aar] AndroidManifest.xml:9:9-50
Missing 'package' key attribute on element package at [com.hihonor.mcs:ads-base:1.0.40.300] AndroidManifest.xml:26:9-65
```

#### 触发场景

AAR 的 AndroidManifest.xml 中包含 `<queries>` 元素（Android 11+ 新增），AGP 3.x 的 manifest merger 不认识该元素，将其子元素 `<package>` 误解析为废弃的 manifest 级 `<package>` 元素。

#### 根因分析

| 因素 | 分析 |
|------|------|
| 直接原因 | `<queries>` 在 AGP 4.1+ 才被支持 |
| 影响 AAR | `game-2.0.19.301.aar`、`com.hihonor.mcs:ads-base`、`ppskit` 等 |
| 为什么出错 | AGP 3.x manifest merger 将 `<queries>` 内的 `<package>` 误认为废弃的 manifest 级元素 |

#### 解决方案

在 `app/build.gradle` 中添加 Gradle task，在 manifest 合并前删除所有 AAR 的 `<queries>` 块：

```groovy
android.applicationVariants.all { variant ->
    variant.outputs.all { output ->
        output.processManifest.doFirst {
            def transformsDir = new File(gradle.gradleUserHomeDir, 'caches/transforms-2')
            if (transformsDir.exists()) {
                transformsDir.eachDir { versionDir ->
                    versionDir.eachFileRecurse { file ->
                        if (file.name == 'AndroidManifest.xml' && file.text.contains('<queries>')) {
                            def content = file.text
                            content = content.replaceAll(/[\t ]*<queries>[\s\S]*?<\/queries>\s*\n?/, '')
                            file.write(content)
                        }
                    }
                }
            }
        }
    }
}
```

> ⚠️ 注意：此方案也会将本地 AAR（如 game-2.0.19.301.aar）中的 `<queries>` 一并删除。

#### 相关文件

- `app/build.gradle`

---

### 记录 #10: 构建工具链版本冲突 — Java 8 + AGP 7.4.2 + asplugin AGP 3.3.0 三向不兼容

**日期**: 2026-06-30
**来源**: 构建日志 (配置阶段)
**严重程度**: 构建失败（无法配置项目）

#### 错误日志

```
Could not resolve com.android.tools.build:gradle:3.3.0.
  Required by: project : > com.hihonor.mcs:asplugin:2.0.1.300
Could not resolve com.android.tools.build:gradle:7.4.2.
  Required by: project : > com.android.application:7.4.2
  Incompatible because this component declares a component compatible with Java 11
  and the consumer needed a component compatible with Java 8
```

#### 触发场景

`./gradlew assembleDebug`（首次构建，Java 8 环境）

#### 根因分析

| 因素 | 分析 |
|------|------|
| 直接原因 | 三个组件版本互相冲突：Java 8、AGP 7.4.2、asplugin(→AGP 3.3.0) |
| 冲突 1 | AGP 7.4.2 需要 Java 11+ |
| 冲突 2 | asplugin:2.0.1.300 依赖 AGP 3.3.0 |
| 冲突 3 | Gradle 7.5.1 解析 AGP 7.x 需要 Java 11+ |

#### 解决方案

**三步降级方案**：

**Step 1**: 降级 Gradle (7.5.1 → 5.6.4)
```properties
# gradle/wrapper/gradle-wrapper.properties
distributionUrl=https\://services.gradle.org/distributions/gradle-5.6.4-bin.zip
```

**Step 2**: 降级 AGP (7.4.2 → 3.6.4)，改用 buildscript 声明（不用 plugins 块）
```groovy
// build.gradle (root)
buildscript {
    repositories { google(); mavenCentral(); ... }
    dependencies {
        classpath 'com.android.tools.build:gradle:3.6.4'
        classpath 'com.hihonor.mcs:asplugin:2.0.1.300'
    }
}
allprojects {
    repositories { google(); mavenCentral(); ... }
}
```

**Step 3**: 移除 `settings.gradle` 中的 `dependencyResolutionManagement`（Gradle 6.8+ 才支持）

**Step 4**: 切换 JDK 到 11（解决 AAR class 文件的 MODULE 属性兼容性）
```properties
# gradle.properties
org.gradle.java.home=E:/software/jvms/store/11.0.30
```

> ⚠️ `asplugin` 要求 AGP 3.3.0，但实测 AGP 3.6.4 兼容。不要用 AGP 4.x+（asplugin 不兼容）。

#### 修改文件清单

| 文件 | 变更 |
|------|------|
| `gradle/wrapper/gradle-wrapper.properties` | Gradle 7.5.1 → 5.6.4 |
| `build.gradle` (root) | AGP 移至 buildscript classpath + allprojects repositories |
| `settings.gradle` | 移除 dependencyResolutionManagement |
| `app/build.gradle` | plugins → apply plugin; API 方法名适配 |
| `gradle.properties` | Jetifier 关闭 + JDK 11 路径 |

---

### 记录 #9: Unity 层 ClassNotFoundException 警告（非致命）

**日期**: 2026-06-26
**来源**: adb logcat Unity 日志
**严重程度**: 警告（不影响游戏运行）

#### 错误日志

```
E/Unity: AndroidJavaException: java.lang.ClassNotFoundException: 
  com.facebook.internal.FetchedAppSettingsManager
  com.unity.androidnotifications.UnityNotificationManager
  com.gadsme.nativeplugin.WebTexture
  com.android.billingclient.api.PurchasesUpdatedListener
```

#### 触发场景

Unity 引擎启动后，通过 AndroidJavaObject/AndroidJavaClass 反射调用各 Unity Plugin 的 Java 类，但部分类在 APK 中不存在。

#### 根因分析

| 因素 | 分析 |
|------|------|
| 直接原因 | Unity C# 代码通过 JNI 调用特定 Java 类，但这些类未打包到 APK 中 |
| 影响 | Unity 内部 `try-catch` 捕获异常，不导致崩溃。仅对应功能不可用 |
| 可能原因 1 | 这些 SDK 的 Java 部分在 `javaScaffoding/classes.all.dex.jar` 中未包含 |
| 可能原因 2 | 对应的 Unity Plugin 在导出时未勾选相关功能 |

#### 解决方案

不影响游戏正常运行，可忽略。如需修复：
- 将缺失类的 SDK 重新打包到 `javaScaffoding/classes.all.dex.jar`
- 或从 Unity 项目中移除未使用的 Plugin

#### 相关文件

- `app/javaScaffoding/classes.all.dex.jar`

---

### 记录 #8: NoClassDefFoundError — com.hihonor.adsdk.base.AdSlot$Builder

**日期**: 2026-06-26
**来源**: adb logcat 运行时崩溃日志
**严重程度**: 致命（应用启动即闪退）

#### 错误日志

```
FATAL EXCEPTION: main
Process: com.jccx.rdcgc.honor, PID: 12084
java.lang.NoClassDefFoundError: Didn't find class Lcom/hihonor/adsdk/base/AdSlot$Builder;
    at com.ys.sdk.SDK.onCreate(Unknown Source:23)
    at com.android.common.SDKUtils.onCreate(SDKUtils.java:125)
    at com.fakerandroid.boot.FakerActivity.onCreate(FakerActivity.java:43)
```

#### 触发场景

`SplashActivity`（正常显示） → 约 27 秒后 → `AliceActivity.onCreate()` → `GameMainActivity.onCreate()` → `SDKUtils.onCreate()` → YS SDK 初始化 → `com.hihonor.adsdk.base.AdSlot$Builder` 类找不到 → **延迟闪退**

> ⚠️ 关键发现：此崩溃不在 SplashActivity 启动时立即发生，而是在 AliceActivity（FakerAndroid 壳 Activity）初始化 YS SDK 时才触发。初次检查（5 秒内）看不到崩溃日志，必须等待 30 秒以上才能捕获。

#### 根因分析

| 因素 | 分析 |
|------|------|
| 直接原因 | YS 渠道 SDK 依赖旧版荣耀广告 SDK 的 `com.hihonor.adsdk.base.AdSlot$Builder` 类，但 Gradle 依赖配置了不存在的版本 |
| 预兆日志 | 构建时无报错，仅运行时崩溃（Gradle 静默失败） |
| 根因 1 | `com.hihonor.mcs.lite:ads-lite:16.0.7.300` 在荣耀 Maven 仓库不存在（**404**） |
| 根因 2 | YS SDK 编译时依赖的是旧版 `com.hihonor.mcs:ads-lite`（包名 `mcs` 而非 `mcs.lite`） |

#### 解决方案

```groovy
// 错误：不存在的版本
// implementation 'com.hihonor.mcs.lite:ads-lite:16.0.7.300'

// 正确：使用旧版（仓库返回 200）
implementation 'com.hihonor.mcs:ads-lite:1.0.40.300'
implementation 'com.hihonor.mcs:ads-tools:1.0.40.300'
```

#### 验证方法

```bash
# 1. 确认远端 POM 可用
curl -sL -o /dev/null -w "%{http_code}" \
  "https://developer.hihonor.com/repo/com/hihonor/mcs/ads-lite/1.0.40.300/ads-lite-1.0.40.300.pom"

# 2. 确认 APK 中包含 adsdk 类
unzip -p app-debug.apk classes3.dex | grep -a -c "adsdk"

# 3. 启动测试
adb shell am start -n com.jccx.rdcgc.honor/com.fakerandroid.boot.FakerActivity
adb logcat -v time -d | grep "FATAL EXCEPTION"  # 应无输出
```

#### 相关文件

- `app/build.gradle`
- `app/libs/ys_honor_v1.0.40.300_1.2.4.1.aar`

---

### 记录 #7: mergeDexRelease 重复类冲突 + AAPT 资源冲突 + ClassNotFoundException

**日期**: 2026-06-26
**来源**: 构建日志 + 运行时崩溃日志
**严重程度**: 构建失败 / 致命闪退
**详情**: 参见旧版 SKILL 文档（涉及 smali 与 Gradle 重复类删除 + support→AndroidX 迁移）

---

### 记录 #6: 闪退（启动崩溃）— MAIN/LAUNCHER Intent Filter 缺失

**日期**: 2026-06-26
**来源**: FakerAndroid 项目代码审查
**严重程度**: 致命
**详情**: AndroidManifest.xml 中 FakerActivity 的 MAIN/LAUNCHER intent-filter 被注释。修复方式：取消注释 或 使用 `adb shell am start` 绕过。

---

### 记录 #5: mergeDexRelease 失败 — smali 与 Gradle 依赖重复类冲突

**日期**: 2026-06-26
**来源**: 构建日志
**严重程度**: 构建失败

---

### 补充记录: 构建警告 — stableIdsDebug public.xml 未找到

> **⚠️ 已废弃 (2026-07-10)**：原补充记录认为“空 public.xml”是警告，实为致命构建失败。完整原因与修复请见 **记录 #20**。该补充记录保留作为历史参考。

**日期**: 2026-06-26
**来源**: FakerAndroid 构建日志
**严重程度**: ~~警告~~ **致命 (纠正后)** — 空 public.xml → AAPT2 拒读 → `processXxxResources` 失败

#### 原始描述

FakerAndroid 插件的 `stableIdsDebug` 任务尝试读取 `res/values/public.xml` 但文件不存在。原方案“创建空文件”**仍然失败**，因 AAPT2 要求 public.txt 至少含一条合法条目。

#### 正确修复

参见 **记录 #20**。需在 `public.xml` 中填入真实资源条目，并注意 Gradle build cache 可能缓存空产物。

---

### 记录 #4: Unity IL2CPP / FakerAndroid 初始化失败（无声崩溃）

### 记录 #3: Splash 卡死 — 开屏广告 SDK 类缺失

### 记录 #2: Resources$NotFoundException — Resource ID #0xffffffff

### 记录 #1: NoClassDefFoundError — AdSlot.Builder (荣耀广告SDK)

> 记录 #1–#4 的完整内容保留在旧版 SKILL 中，核心要点已提炼到「核心知识提炼」章节。

---

## 九、工具与模板索引

本 SKILL 附带如下辅助资源：

| 目录 | 说明 | 关键文件 |
|------|------|----------|
| `tools/` | 可执行脚本和 Gradle 片段 | `verify-dependency.sh`, `check-apk-classes.sh`, `gradle-stableids-fix.gradle` |
| `reference/` | 关联文档索引 | `README.md` (指向项目文档和外部链接) |
| `template/` | 可复用代码模板 | `xml/public.xml`, `xml/AndroidManifest-activity.xml`, `gradle/honor-ads-dependency.gradle`, `java/ProxySplashActivity.java`, `gradle/desugaring-config.gradle` |

---

## 十、未来错误记录模板

> 遇到新错误时，复制下方模板追加到「错误处理记录」章节最上方。

```markdown
### 记录 #N: [错误类型] — [简要描述]

**日期**: YYYY-MM-DD
**来源**: (用户日志 / 构建日志 / 测试过程)
**严重程度**: (致命 / 错误 / 警告)

#### 错误日志

```
粘贴完整错误日志
```

#### 触发场景

描述什么操作导致了这个错误

#### 根因分析

| 因素 | 分析 |
|------|------|
| 直接原因 | |
| 预兆日志 | |
| 调用链 | |
| 根因 1 | |
| 根因 2 | |

#### 解决方案

详细描述解决步骤

#### 验证方法

```bash
如何确认修复有效
```

#### 相关文件

- 文件路径
```
