---
name: ad-sdk-cleanup-guide
description: 适用于 FakerAndroid + Unity IL2CPP 游戏项目的旧广告 SDK 安全清理指南。当需要更换广告 SDK 时，识别项目中可安全删除的 SDK 文件、代码和资源，不影响核心游戏功能。
disable-model-invocation: false
---

# 旧广告 SDK 安全清理指南

适用于 FakerAndroid + Unity IL2CPP 的 Android 游戏项目（如 tank-battle / slashroyal）。当需要从 AppLovin MAX + 多广告源（穿山甲、Facebook、Google Ads、Mintegral、UnityAds 等）切换为新广告 SDK 时，按本指南**分步安全删除**旧 SDK 的代码、资源、Native 库和配置，**每步删除后构建测试 + git 提交**，确保不影响核心游戏功能。

---

## 工作流程总览

```
Phase 0: 准备工作
    ↓  git commit 初始状态
Phase 1: 删除 javaScaffoding 广告字节码
    ↓  git commit → 构建 → adb 安装测试
Phase 2: 删除 jniLibs Native .so 库
    ↓  git commit → 构建 → adb 安装测试
Phase 3: 删除 assets 广告资源
    ↓  git commit → 构建 → adb 安装测试
Phase 4: 清理 Java 广告工具类
    ↓  git commit → 构建 → adb 安装测试
Phase 5: 清理 AndroidManifest 广告组件
    ↓  git commit → 构建 → adb 安装测试
Phase 6: 清理 C++ Hook 广告函数
    ↓  git commit → 构建 → adb 安装测试
Phase 7: 清理 res 多语言 (可选)
    ↓  git commit → 构建 → adb 安装测试
Phase 8: 最终验证
```

---

## 项目结构全景

```
game-app/
├── build.gradle                  ← 顶层构建配置
├── app/
│   ├── build.gradle              ← 应用构建配置（依赖、签名、sensitiveOptions）
│   ├── javaScaffoding/           ← FakerAndroid 预编译字节码 (classes.all.dex.jar)
│   │   └── classes.all.dex.jar   ← 包含所有广告 SDK 的编译后 dex
│   ├── libs/                     ← 手动添加的 .jar / .aar 依赖
│   ├── src/main/
│   │   ├── AndroidManifest.xml   ← 组件注册 + 权限声明
│   │   ├── assets/               ← Unity 资源 + 广告 SDK 静态文件
│   │   ├── cpp/                  ← FakerAndroid C++ Hook 代码
│   │   │   ├── native-lib.cpp    ← 广告相关 Hook 注册
│   │   │   └── Il2cpp-Scaffolding-ARM64/  ← IL2CPP 函数签名
│   │   ├── jniLibs/arm64-v8a/    ← Native .so 库
│   │   ├── java/                 ← 应用 Java 源码
│   │   │   └── com/android/
│   │   │       ├── boot/         ← App.java, MainActivity.java
│   │   │       └── common/       ← SDK 工具类 (SDKUtils.java 等)
│   │   ├── res/                  ← 资源文件
│   │   ├── smali/                ← Smali 补丁代码
│   │   └── ...
│   └── ...
```

---

## Phase 0: 准备工作

### 0.1 初始状态检查

```bash
# 确认当前 git 工作区干净
git status

# 确认项目可正常构建
./gradlew clean assembleDebug
```

### 0.2 备份初始状态

```bash
# 如果还有未提交的重要修改，先提交
git add -A
git commit -m "chore: backup before ad SDK cleanup"

# 打 tag 标记初始状态，方便回退
git tag before-ad-cleanup
```

### 0.3 确认旧 SDK 文件清单

```bash
# 查看 javaScaffoding 中的广告 SDK 包
ls app/javaScaffoding/ | grep -v -E "(androidx|okhttp|okio|kotlin|javax|dagger|META-INF)"

# 查看 jniLibs 中的第三方库
ls app/src/main/jniLibs/arm64-v8a/ | grep -v -E "(libil2cpp|libunity|libmain|lib_burst_generated)"

# 查看 assets 中的广告资源
ls app/src/main/assets/*.js app/src/main/assets/*.html app/src/main/assets/*.txt app/src/main/assets/*.pro 2>/dev/null

# 查看 Java 广告工具类
find app/src/main/java/com/android/common -name "*.java"
```

### 0.4 连接测试设备并准备 logcat

```bash
# 确认设备已连接
adb devices

# 安装当前版本 APK 确认游戏能正常运行
adb install -r app/build/outputs/apk/debug/app-debug.apk

# 启动游戏查看正常启动日志
adb logcat -c
adb shell am start -n com.jccx.rdcgc.honor/com.ys.sdk.SplashActivity
# 确认游戏可正常启动到主界面，无崩溃日志
```

---

## Phase 1: 删除 javaScaffoding 中的广告 SDK 字节码

### 1.1 删除广告 SDK 包目录

```bash
cd app/javaScaffoding/

# 删除所有广告 SDK 的包目录
rm -rf com/applovin/
rm -rf com/bytedance/ com/bykv/ com/pgl/
rm -rf com/facebook/
rm -rf com/google/  # 注意：此目录可能包含新 SDK 需要的 google 基础库，请先确认
rm -rf com/inmobi/ com/ironsource/ com/mbridge/
rm -rf com/my/ com/unity/ com/vungle/ com/yandex/
rm -rf com/digitalturbine/ com/fyber/
rm -rf com/safedk/
rm -rf com/squareup/
rm -rf com/iad/
rm -rf com/monetization/  # 自建广告封装层，如新 SDK 有替代则删除

cd ../..
```

**保留目录确认：** 以下目录不要删除（可能被新 SDK 依赖）

```bash
# 确认保留
ls app/javaScaffoding/androidx/         # AndroidX 支持库
ls app/javaScaffoding/okhttp3/          # OkHttp 网络库
ls app/javaScaffoding/okio/             # OkIO
ls app/javaScaffoding/kotlin/           # Kotlin 运行时
ls app/javaScaffoding/javax/            # Java 扩展
ls app/javaScaffoding/mad/royale/tanks/ # 游戏 R 类
```

### 1.2 删除后检查是否还有残留引用

```bash
# 在 native-lib.cpp 中搜索是否还有已删除包的引用
grep -n "applovin\|bytedance\|facebook\|google/ads\|inmobi\|ironsource\|mbridge\|unityads\|vungle\|yandex" app/src/main/cpp/native-lib.cpp

# 在 Java 源码中搜索
grep -rn "applovin\|bytedance\|facebook" app/src/main/java/com/android/

# 在 AndroidManifest 中搜索
grep -n "applovin\|bytedance\|facebook" app/src/main/AndroidManifest.xml
```

### 1.3 构建 + 提交

```bash
# 构建设置为 Debug（方便测试）
./gradlew clean assembleDebug

# 如果构建失败，检查编译错误，恢复缺失的基础库
# 常见错误：NoClassDefFoundError for com.google.xxx → 检查是否误删了 google 基础库

# 构建成功后安装测试
adb install -r app/build/outputs/apk/debug/app-debug.apk

# 清理旧日志，启动游戏
adb logcat -c
adb shell am start -n com.jccx.rdcgc.honor/com.ys.sdk.SplashActivity

# 抓取 10 秒日志分析
adb logcat -d -v threadtime *:E 2>/dev/null | grep -E "(FATAL|CRASH|Exception|Error|ANR)" | head -20

# 检查是否有 NoClassDefFoundError
adb logcat -d | grep -i "NoClassDefFoundError\|ClassNotFoundException"
```

**测试通过标准：**
- 游戏成功启动到主界面
- logcat 中无 `FATAL EXCEPTION`
- logcat 中无 `NoClassDefFoundError` / `ClassNotFoundException`
- 核心游戏功能正常（进关卡、操作等）

```bash
# 测试通过后提交
git add -A
git commit -m "Phase 1: remove ad SDK bytecode from javaScaffoding"

# 打 tag
git tag phase1-javaScaffoding-cleanup
```

**测试失败处理：**

如果出现 `NoClassDefFoundError: Didn't find class com/xxxx/Xxx`：

```bash
# 1. 查看具体缺少什么类
adb logcat -d | grep "NoClassDefFoundError"

# 2. 判断该类属于哪个 SDK 包
# 3. 如果是误删了基础库（如 google 基础库），将其恢复
# 4. 如果是游戏逻辑引用的广告封装类，需要保留或提供新实现
```

---

## Phase 2: 删除 jniLibs Native .so 库

### 2.1 删除穿山甲 Native 库

```bash
cd app/src/main/jniLibs/arm64-v8a/

# 删除穿山甲加密和监控库
rm -f libEncryptorP.so
rm -f libtobEmbedPagEncrypt.so
rm -f libapminsighta.so libapminsightb.so
rm -f libbuffer_pg.so libfile_lock_pg.so

cd ../../../../..
```

**保留确认：**

```bash
# 确认 Unity 核心库未误删
ls -lh app/src/main/jniLibs/arm64-v8a/libil2cpp.so
ls -lh app/src/main/jniLibs/arm64-v8a/libunity.so
ls -lh app/src/main/jniLibs/arm64-v8a/libmain.so
ls -lh app/src/main/jniLibs/arm64-v8a/lib_burst_generated.so
```

### 2.2 构建 + 测试 + 提交

```bash
./gradlew clean assembleDebug

# 安装测试
adb install -r app/build/outputs/apk/debug/app-debug.apk

# 测试游戏启动
adb logcat -c
adb shell am start -n {当前项目包名}/{当前项目主启动类}

# 检查崩溃——Native 库缺失通常导致 dlopen 失败
adb logcat -d | grep -E "(dlopen|link_image|cannot locate|FATAL|libEncryptor)"
```

**测试通过标准：**
- 游戏正常启动
- 无 `dlopen` 失败日志
- 无 `UnsatisfiedLinkError`

```bash
# 通过后提交
git add -A
git commit -m "Phase 2: remove Pangle native .so libraries from jniLibs"
git tag phase2-jniLibs-cleanup
```

---

## Phase 3: 删除 assets 中的广告资源文件

### 3.1 删除广告资源

```bash
cd app/src/main/assets/

rm -f dt-mraid-video-controller.js
rm -f dt-omsdk-mraid-video-tracker.js
rm -f fyb_iframe_endcard_tmpl.html fyb_static_endcard_tmpl.html
rm -f ia_js_load_monitor.txt ia_mraid_bridge.txt
rm -f omid-session-client-v1.js
rm -f tt_mime_type.pro
rm -f vpaid_html_template.html
rm -f cid rv_binddatas.xml

cd ../../../..
```

**保留确认：**

```bash
# 确认 Unity 游戏数据未误删
ls app/src/main/assets/bin/Data/Managed/Metadata/ 2>/dev/null | head -5
```

### 3.2 构建 + 测试 + 提交

```bash
./gradlew clean assembleDebug

adb install -r app/build/outputs/apk/debug/app-debug.apk
adb logcat -c
adb shell am start -n com.jccx.rdcgc.honor/com.ys.sdk.SplashActivity

# 检查是否影响广告加载（通常 JS/HTML 缺失不会导致崩溃）
adb logcat -d | grep -i "error\|exception\|failed"
```

```bash
git add -A
git commit -m "Phase 3: remove ad resource files from assets"
git tag phase3-assets-cleanup
```

---

## Phase 4: 清理 Java 广告工具类 & 修改入口代码

### 4.1 删除广告工具类

```bash
# 删除广告归因和工具类
rm -rf app/src/main/java/com/android/common/appsflyer/
rm -rf app/src/main/java/com/android/common/fb/
rm -rf app/src/main/java/com/android/common/mu/
rm -rf app/src/main/java/com/android/common/yd/
rm -f  app/src/main/java/com/android/common/RewardedVideoUtil.java

# 删除 smali 广告归因
rm -rf app/src/main/smali/com/android/installreferrer/
```

**保留确认：**

```bash
# 确认内购类保留（如需保留 IAP）
ls app/src/main/java/com/android/common/billing/ 2>/dev/null
```

### 4.2 修改 SDKUtils.java

**修改前确认内容：**

```bash
cat app/src/main/java/com/android/common/SDKUtils.java
```

将文件内容替换为占位实现（去掉旧 SDK 初始化调用，保留空方法体以便编译通过）：

```java
package com.android.common;

import android.app.Activity;
import android.view.KeyEvent;

public class SDKUtils {
    public static void init(android.content.Context context) {
        // 旧 SDK 初始化已移除
        // 在此处添加新 SDK 初始化代码
    }

    public static void onCreate(Activity activity) {
        // 旧 SDK 初始化已移除
    }

    public static void onResume(Activity activity) {
    }

    public static void onPause(Activity activity) {
    }

    public static void onRestart(Activity activity) {
    }

    public static boolean onKeyDown(Activity activity, int keyCode, KeyEvent event) {
        return false;
    }
}
```

### 4.3 修改 App.java

检查 `App.java` 中是否还有旧 SDK 的初始化调用：

```bash
grep -n "SDKUtils\|AppLovin\|adapter\|init(" app/src/main/java/com/android/boot/App.java
```

如果只有 `SDKUtils.init(this)` — 保留即可，SDKUtils 已替换为空实现。

### 4.4 构建 + 测试 + 提交

```bash
./gradlew clean assembleDebug

adb install -r app/build/outputs/apk/debug/app-debug.apk
adb logcat -c
adb shell am start -n com.jccx.rdcgc.honor/com.ys.sdk.SplashActivity

# 重点检查启动时有没有因为调用了已删除的广告类而崩溃
adb logcat -d | grep -E "(FATAL|Exception|Error|SDKUtils)"
```

```bash
git add -A
git commit -m "Phase 4: clean up Java ad utility classes"
git tag phase4-java-cleanup
```

---

## Phase 5: 清理 AndroidManifest.xml 广告组件

### 5.1 移除广告相关声明

编辑 `app/src/main/AndroidManifest.xml`，移除以下内容：

```xml
<!-- 删除：Firebase 服务（如不使用 Firebase 广告） -->
<service android:name="com.google.firebase.components.ComponentDiscoveryService" .../>

<!-- 删除：WorkManager（广告 SDK 后台任务） -->
<service android:name="androidx.work.impl.background.systemalarm.SystemAlarmService" .../>
<service android:name="androidx.work.impl.background.systemjob.SystemJobService" .../>
<service android:name="androidx.work.impl.foreground.SystemForegroundService" .../>
<receiver android:name="androidx.work.impl.utils.ForceStopRunnable$BroadcastReceiver" .../>
<receiver android:name="androidx.work.impl.background.systemalarm.ConstraintProxy$BatteryChargingProxy" .../>
<receiver android:name="androidx.work.impl.background.systemalarm.ConstraintProxy$BatteryNotLowProxy" .../>
<receiver android:name="androidx.work.impl.background.systemalarm.ConstraintProxy$StorageNotLowProxy" .../>
<receiver android:name="androidx.work.impl.background.systemalarm.ConstraintProxy$NetworkStateProxy" .../>
<receiver android:name="androidx.work.impl.background.systemalarm.RescheduleReceiver" .../>

<!-- 删除：Google Play Services / 广告 -->
<meta-data android:name="com.google.android.gms.version" .../>
<uses-library android:name="org.apache.http.legacy" .../>

<!-- 删除：BILLING 权限（如果不保留 IAP） -->
<uses-permission android:name="com.android.vending.BILLING" />

<!-- FakerAndroid stamp / Google Play 印记（如不再使用原包名发布则删除） -->
<meta-data android:name="com.android.dynamic.apk.fused.modules" .../>
<meta-data android:name="com.android.stamp.source" .../>
<meta-data android:name="com.android.stamp.type" .../>
<meta-data android:name="com.android.vending.splits" .../>
<meta-data android:name="com.android.vending.derived.apk.id" .../>
```

### 5.2 构建 + 测试 + 提交

```bash
./gradlew clean assembleDebug

adb install -r app/build/outputs/apk/debug/app-debug.apk
adb logcat -c
adb shell am start -n com.jccx.rdcgc.honor/com.ys.sdk.SplashActivity

# 检查 PackageManager 报错（缺少组件声明）
adb logcat -d | grep -E "(FATAL|ClassNotFoundException|android.app.ActivityNotFoundException)"
```

```bash
git add -A
git commit -m "Phase 5: clean up ad components from AndroidManifest"
git tag phase5-manifest-cleanup
```

---

## Phase 6: 清理 C++ Hook 广告函数

> **⚠️ 最高风险步骤** — 不要一次性删除太多 Hook，每次只注释掉 2-3 个，逐步验证。

### 6.1 第一步：删除 GDPR 和类重定向 Hook（低风险）

编辑 `app/src/main/cpp/native-lib.cpp`，在 `Java_com_android_boot_App_fakeApp()` 中找到：

```cpp
// 注释掉以下安全删除的 Hook
// fakeCpp((void *) AndroidJNISafe_FindClass, (void *)HKAndroidJNISafe_FindClass, ...);
// fakeCpp((void *) UserConsentManager_HandleGdpr, (void *)HKUserConsentManager_HandleGdpr, ...);
```

同时删除对应的 Hook 函数实现（找到 `HKAndroidJNISafe_FindClass` 和 `HKUserConsentManager_HandleGdpr` 的函数体并注释掉）。

### 6.2 构建 + 测试

```bash
./gradlew clean assembleDebug
adb install -r app/build/outputs/apk/debug/app-debug.apk
adb logcat -c
adb shell am start -n com.jccx.rdcgc.honor/com.ys.sdk.SplashActivity

# 检查 Native 层崩溃
adb logcat -d | grep -E "(FATAL|signal|tombstone|CRASH)"
adb logcat -d -s xNative:V 2>/dev/null
```

```bash
git add -A
git commit -m "Phase 6a: remove GDPR and class redirect Hooks"
```

### 6.3 第二步：删除网络检测跳过 Hook（中风险）

```cpp
// 注释掉网络检测跳过系列 Hook（保留评估后需要的）
// fakeCpp((void *) InternetConnetction_CheckInternetAvailabilityInstant, ...);
// fakeCpp((void *) InternetConnetction_get_IsHasConnection, ...);
// fakeCpp((void *) InternetConnectionCanvas_get_HaveConnection, ...);
// fakeCpp((void *) InternetConnetction_GetHtmlFromUri, ...);
// fakeCpp((void *) NetworkStatusProvider_get_ConnectionStatus, ...);
// fakeCpp((void *) InternetConnetction_Start, ...);
// fakeCpp((void *) InternetConnetction_FixedUpdate, ...);
// fakeCpp((void *) InternetConnetction_Test, ...);
// fakeCpp((void *) InternetConnectionCanvas_StartCheck, ...);
// fakeCpp((void *) ButtonInternetChecker_Start, ...);
// fakeCpp((void *) ButtonInternetChecker_FixedUpdate, ...);
```

### 6.4 构建 + 测试 + 提交

```bash
./gradlew clean assembleDebug
adb install -r app/build/outputs/apk/debug/app-debug.apk
adb logcat -c
adb shell am start -n com.jccx.rdcgc.honor/com.ys.sdk.SplashActivity

# 测试游戏内网络相关功能是否正常
adb logcat -d | grep -E "(FATAL|signal|tombstone|CRASH)"
```

```bash
git add -A
git commit -m "Phase 6b: remove internet check Hooks"
git tag phase6-hooks-cleanup
```

---

## Phase 7: 清理 res 多语言目录（可选）

### 7.1 识别广告 SDK 多语言目录

```bash
# 列出所有 values-XX 目录
ls -d app/src/main/res/values-*
```

**建议保留：** `values/`、`values-zh/`、`values-en/`
**可删除：** 其他 `values-XX/` 目录（大多为广告 SDK 的多语言字符串）

### 7.2 构建 + 测试 + 提交

```bash
# 先删除一个不常用的语言目录测试
rm -rf app/src/main/res/values-pl/

./gradlew clean assembleDebug
adb install -r app/build/outputs/apk/debug/app-debug.apk
adb logcat -c
adb shell am start -n com.jccx.rdcgc.honor/com.ys.sdk.SplashActivity

# 确认无资源相关错误
adb logcat -d | grep -i "resources\|NotFoundException"
```

如果测试通过，继续删除其余语言目录（保留 `values/`、`values-zh/`、`values-en/`）：

```bash
git add -A
git commit -m "Phase 7: remove ad SDK multilingual resource directories"
git tag phase7-res-cleanup
```

---

## Phase 8: 最终验证

### 8.1 编译 Release 版本 APK

```bash
./gradlew clean assembleRelease
```

### 8.2 安装并全面测试

```bash
# 安装 Release APK
adb install -r app/build/outputs/apk/release/app-release.apk

# 清除应用数据（模拟首次安装）
adb shell pm clear com.jccx.rdcgc.honor

# 启动游戏
adb shell am start -n com.jccx.rdcgc.honor/com.ys.sdk.SplashActivity

# 监控启动过程日志（持续 30 秒）
adb logcat -v threadtime *:E 2>/dev/null | head -100

# 检查关键崩溃指标
adb logcat -d | grep -c "FATAL EXCEPTION"
adb logcat -d | grep -c "am_crash"
adb logcat -d | grep -c "am_anr"
```

### 8.3 验证 APK 大小变化

```bash
# 对比清理前后的 APK 大小
ls -lh app/build/outputs/apk/release/app-release.apk
# 预期至少减少 20-50 MB
```

### 8.4 提交最终状态

```bash
git tag after-ad-cleanup
git log --oneline before-ad-cleanup..HEAD
```

### 8.5 删除总结报告

```bash
# 查看所有 phase 的提交记录
git --no-pager log --oneline --decorate before-ad-cleanup..HEAD

# 生成删除文件统计
git diff --stat before-ad-cleanup..HEAD

# 查看 APK 大小变化
echo "Before: $(git show before-ad-cleanup:app/build/outputs/apk/debug/app-debug.apk 2>/dev/null | wc -c) bytes"
echo "After:  $(wc -c < app/build/outputs/apk/debug/app-debug.apk) bytes"
```

---

## 完整 adb 日志分析命令速查

### 启动游戏并抓取完整日志

```bash
# 方法 1：单次启动抓取
adb logcat -c
adb shell am start -n com.jccx.rdcgc.honor/com.ys.sdk.SplashActivity
sleep 15
adb logcat -d -v threadtime > full_log.txt

# 方法 2：实时过滤
adb logcat -c
adb shell am start -n com.jccx.rdcgc.honor/com.ys.sdk.SplashActivity &
adb logcat -v threadtime | grep -E "(FATAL|CRASH|Error|Exception|NativeCras|tombstone)" > crash_filter.txt
```

### 各阶段专用过滤命令

| 阶段 | 过滤命令 | 查找内容 |
|------|---------|---------|
| Phase 1 | `adb logcat -d \| grep -i "NoClassDefFoundError\|ClassNotFoundException"` | 缺少的广告 SDK 类 |
| Phase 2 | `adb logcat -d \| grep -E "(dlopen\|link_image\|UnsatisfiedLink)"` | Native 库加载失败 |
| Phase 3 | `adb logcat -d \| grep -i "error\|exception"` | 广告资源缺失错误 |
| Phase 4 | `adb logcat -d \| grep -i "SDKUtils\|FATAL"` | Java 工具类初始化异常 |
| Phase 5 | `adb logcat -d \| grep -E "(ActivityNotFound\|ClassNotFound)"` | Manifest 组件缺失 |
| Phase 6 | `adb logcat -d \| grep -E "(signal 11\|signal 6\|tombstone\|FATAL)"` | Native 崩溃 |
| Phase 8 | `adb logcat -d \| grep -c "FATAL EXCEPTION"` | 整体崩溃数量 |

---

## 快速回退方案

如果某一步构建或测试失败，需要快速回退：

```bash
# 回退到上一个 commit（保留已做的修改在工作区）
git reset --soft HEAD~1

# 或者完全恢复到上一个 tag
git checkout --force phaseX-xxx  # 替换为上一个 tag 名

# 查看所有 tag
git tag | grep phase
```

---

## 可安全删除的文件完整清单

### 1️⃣ javaScaffoding — 广告 SDK 字节码

| 包路径 | 对应 SDK | 操作 |
|--------|---------|------|
| `com/applovin/` | AppLovin MAX SDK + 所有 Adapter | ✅ **删除** |
| `com/bytedance/` | 穿山甲 Pangle (PAG API) | ✅ **删除** |
| `com/bykv/` | 火山引擎 (Pangle 依赖) | ✅ **删除** |
| `com/pgl/` | Pangle 安全/防作弊库 | ✅ **删除** |
| `com/facebook/` | Facebook Audience Network + FB 社交 SDK | ✅ **删除** |
| `com/google/` | Google Play Services Ads / AdMob | ✅ **删除** |
| `com/inmobi/` | InMobi 广告 SDK | ✅ **删除** |
| `com/ironsource/` | IronSource 广告 SDK | ✅ **删除** |
| `com/mbridge/` | Mintegral 广告 SDK | ✅ **删除** |
| `com/my/` | myTarget 广告 SDK + 追踪器 | ✅ **删除** |
| `com/unity/` | Unity Ads SDK | ✅ **删除** |
| `com/vungle/` | Vungle 广告 SDK | ✅ **删除** |
| `com/yandex/` | Yandex 广告 SDK | ✅ **删除** |
| `com/digitalturbine/` | Digital Turbine (Fyber) | ✅ **删除** |
| `com/fyber/` | Fyber 广告 SDK | ✅ **删除** |
| `com/safedk/` | SafeDK 广告安全壳 | ✅ **删除** |
| `com/monetization/ads/` | 自建广告封装层（mediation/appopenad 等） | ⚠️ **需替换为新SDK实现** |
| `com/squareup/` | Square 库 (广告 SDK 依赖) | ✅ **删除** |
| `com/iad/` | IAB OM SDK (广告可见性) | ✅ **删除** |

**保留目录：** `androidx/`、`okhttp3/`、`okio/`、`kotlin/`、`kotlinx/`、`javax/`、`dagger/`、`mad/royale/tanks/`

### 2️⃣ Native .so 库

| 文件 | 说明 | 操作 |
|------|------|------|
| `libEncryptorP.so` | 穿山甲加密库 | ✅ **删除** |
| `libtobEmbedPagEncrypt.so` | 穿山甲加密库 | ✅ **删除** |
| `libapminsighta.so` / `libapminsightb.so` | APM 监控 | ✅ **删除** |
| `libbuffer_pg.so` / `libfile_lock_pg.so` | 穿山甲依赖 | ✅ **删除** |

**保留：** `libil2cpp.so`、`libunity.so`、`libmain.so`、`lib_burst_generated.so`

### 3️⃣ Assets 广告资源

| 文件 | 操作 |
|------|------|
| `dt-mraid-video-controller.js` | ✅ **删除** |
| `dt-omsdk-mraid-video-tracker.js` | ✅ **删除** |
| `fyb_iframe_endcard_tmpl.html` | ✅ **删除** |
| `fyb_static_endcard_tmpl.html` | ✅ **删除** |
| `ia_js_load_monitor.txt` | ✅ **删除** |
| `ia_mraid_bridge.txt` | ✅ **删除** |
| `omid-session-client-v1.js` | ✅ **删除** |
| `tt_mime_type.pro` | ✅ **删除** |
| `vpaid_html_template.html` | ✅ **删除** |
| `cid` / `rv_binddatas.xml` | ✅ **删除** |

**保留：** `bin/` 目录、字体文件、`UnityServicesProjectConfiguration.json`、`google-services.json`

### 4️⃣ Java 源码 & Smali

| 文件/目录 | 操作 |
|-----------|------|
| `common/RewardedVideoUtil.java` | ✅ **删除** |
| `common/appsflyer/` | ✅ **删除** |
| `common/fb/` | ✅ **删除** |
| `common/mu/` | ✅ **删除** |
| `common/yd/` | ✅ **删除** |
| `smali/com/android/installreferrer/` | ✅ **删除** |
| `common/SDKUtils.java` | ⚠️ **替换为空实现** |
| `common/billing/` | ⚠️ **如需保留 IAP 则保留** |

### 5️⃣ AndroidManifest

- 广告 SDK 的 Service / Activity 声明
- WorkManager 相关组件
- `org.apache.http.legacy` 库声明
- Google Play Store 印记 meta-data
- `com.android.vending.BILLING` 权限（如需保留 IAP 则保留）

### 6️⃣ C++ Hook

```cpp
// 可删除的广告 Hook
fakeCpp((void *) AndroidJNISafe_FindClass, ...);
fakeCpp((void *) UserConsentManager_HandleGdpr, ...);
// 网络检测跳过系列
fakeCpp((void *) InternetConnetction_*, ...);
fakeCpp((void *) ButtonInternetChecker_*, ...);
fakeCpp((void *) InternetConnectionCanvas_*, ...);
fakeCpp((void *) NetworkStatusProvider_*, ...);
```

---

## 常见问题

### Q: 删除后游戏启动崩溃，日志显示 NoClassDefFoundError

这说明某个旧 SDK 的类还在被代码引用。检查：

1. `sensitiveOptions/collapsePackage` 配置中是否引用了已删除的包
2. `native-lib.cpp` 中是否还有对应的 Hook 调用
3. Java 源码 (`App.java` / `SDKUtils.java`) 中是否还有旧 SDK 的初始化代码
4. `classes.all.dex.jar` 中是否有其他类间接引用了被删除的类

### Q: 删除后构建报错

确保保留以下可能被新 SDK 依赖的基础库：

- `androidx/` — AndroidX 支持库
- `okhttp3/`、`okio/` — OkHttp 网络库
- `kotlin/`、`kotlinx/` — Kotlin 运行时
- `javax/` — 标准 Java 扩展

### Q: 如何确认某个包是否可以安全删除？

```bash
# 搜索是否有文件引用该包
grep -r "com/example/sdk" app/src/main/java/
grep -r "com.example.sdk" app/src/main/cpp/
grep -r "com/example/sdk" app/src/main/AndroidManifest.xml
```

### Q: 某步测试失败如何恢复？

```bash
# 软回退（保留修改在暂存区）
git reset --soft HEAD~1

# 或硬回退到上一个 tag
git checkout --force phaseX-xxx  # xxx 为上一步的 tag 名

# 然后修正问题，重新提交
```

---

## 项目经验记录

> **每次完成一个项目的广告 SDK 清理后**，将本次遇到的问题、解决方案、发现的新文件/依赖关系记录到下方，持续完善本 SKILL。

### 记录格式

```markdown
### 项目: [项目名称]

**清理日期**: YYYY-MM-DD
**原始 SDK**: AppLovin MAX + 穿山甲 + Facebook + ...
**新接入 SDK**: xxxxx
**清理耗时**: x 小时

#### 遇到的问题

| # | 阶段 | 问题 | 原因 | 解决方案 |
|---|------|------|------|---------|
| 1 | Phase X | 具体错误 | 根因 | 如何解决的 |
| 2 | Phase X | 具体错误 | 根因 | 如何解决的 |

#### 新增的可删除文件/目录

> 记录在本项目中发现但 SKILL 文件清单中未列出的新广告 SDK 文件

- `路径/文件名` — 属于哪个 SDK，是否可以删除

#### 需保留的特殊文件/依赖

> 记录那些看似是广告 SDK 但实际上被游戏或新 SDK 依赖，不能删除的文件

- `路径/文件名` — 被谁依赖，为什么保留

#### 改进建议

> 对本清理流程的改进建议

- 下次可以在 Phase X 之前先做某件事
- 某个步骤的风险评估需要调整
```

### 现有记录

> 下面记录已经完成清理的项目经验。

---

### 项目: tank-battle (参考分析)

**分析日期**: 2026-06-22
**项目类型**: FakerAndroid + Unity IL2CPP
**分析结论**: 未实际执行删除，仅完成文件清单分析和逻辑推演

#### 发现的关键问题

| # | 问题 | 说明 |
|---|------|------|
| 1 | 优量汇(GDT) SDK 完全缺失 | `com.tencent.*` / `com.qq.e.*` 在 javaScaffoding 中不存在，但 AppLovin 的 Mediation 预期加载它，导致 Splash 广告卡死 |
| 2 | res/layout/ 目录缺失 | 渠道 SDK 的 `SplashActivity` 需要布局资源但项目中无 `res/layout/` 目录，导致 `Resources$NotFoundException: Resource ID #0xffffffff` |
| 3 | 穿山甲 SDK 有 API 类但核心类可能不完整 | `com.bytedance.sdk.openadsdk.api.open.PAGAppOpenAd` 存在，但未验证 `core` 包下的所有类是否齐全 |

#### 与 SKILL 文件清单对比

| 文件 | SKILL 清单 | 实际项目 | 结论 |
|------|-----------|---------|------|
| `com/monetization/ads/` | ⚠️ 需替换为新SDK | 存在 | 自建广告封装层，清理时需确认引用 |
| `res/layout/` 目录 | 未单独强调 | 完全缺失 | 需在 Phase 7 前补充检查 `res/` 目录完整性 |

#### 改进建议

1. 在 Phase 0 准备工作增加 `res/` 目录完整性检查
2. Phase 1 的 `rm -rf com/google/` 需增加警告：`com.google/` 下可能包含新 SDK 需要的基础库（如 `com.google.gson`、`com.google.android.gms.common`），应在确认后选择性删除而非整体删除

---

### 项目: slashroyal

**清理日期**: -
**原始 SDK**: -
**新接入 SDK**: -
**清理耗时**: -

> *待清理完成后记录*
