# Tauri + Vue 双模式应用开发 SKILL

## 概述

本 SKILL 总结了使用 Tauri + Vue 开发同时支持桌面模式和浏览器模式的应用程序的经验和最佳实践。

## 核心架构原则

### 1. 适配层模式（Adapter Pattern）

创建统一的适配层，根据运行环境自动选择对应的实现：

```typescript
// src/utils/adapter.ts
export function isDesktopMode(): boolean {
  try {
    return typeof window !== "undefined" && "__TAURI_INTERNALS__" in window;
  } catch {
    return false;
  }
}

// 统一的API接口
export async function someFunction(): Promise<Result> {
  if (isDesktopMode()) {
    // 桌面模式：使用 Tauri API
    return await tauriImplementation();
  } else {
    // 浏览器模式：使用 Web API
    return await browserImplementation();
  }
}
```

### 2. 类型安全的动态导入

使用动态导入避免浏览器模式下加载不必要的 Tauri 依赖：

```typescript
export async function openFileDialog(): Promise<string[] | null> {
  if (isDesktopMode()) {
    const { open } = await import("@tauri-apps/plugin-dialog");
    // 使用 Tauri 对话框
  }
  return null;
}
```

## 关键问题与解决方案

### 问题 1：文件路径 vs DataURL

**问题描述**：
- 桌面模式下，Tauri 后端需要文件路径
- 浏览器模式下，需要使用 DataURL 或 Blob

**解决方案**：
在桌面模式下保存文件路径，浏览器模式下保存 DataURL：

```typescript
export async function createImageItem(file: File, filePath?: string): Promise<ImageItem> {
  // 桌面模式下使用文件路径，浏览器模式下使用 dataURL
  let source: string;
  if (filePath) {
    source = filePath; // 桌面模式：保存路径
  } else {
    source = await new Promise<string>((resolve, reject) => {
      const reader = new FileReader();
      reader.onload = () => resolve(reader.result as string);
      reader.onerror = () => reject(new Error(`读取文件失败`));
      reader.readAsDataURL(file);
    });
  }
  
  return { id: crypto.randomUUID(), source, ... };
}
```

### 问题 2：目录选择与文件加载

**问题描述**：
- 桌面模式可以使用 Tauri 的目录对话框和文件系统API
- 浏览器模式需要使用 `webkitdirectory` 或 File System Access API

**解决方案**：

```typescript
export async function loadFilesFromDirectory(extensions: string[]): Promise<FileDataResult[]> {
  if (isDesktopMode()) {
    // 桌面模式：使用 Tauri API
    const dirPath = await openDirectoryDialog();
    const files = await listDirectoryFiles(dirPath);
    const targetFiles = filterFilesByExtensions(files, extensions);
    
    const results = [];
    for (const file of targetFiles) {
      const data = await readFileAsDataUrl(file.path);
      results.push(data);
    }
    return results;
  } else {
    // 浏览器模式：使用 webkitdirectory
    const files = await selectDirectoryViaInput(extensions);
    const results = [];
    for (const file of files) {
      const dataUrl = await readFileAsDataUrlBrowser(file);
      results.push({ name: file.name, dataUrl, size: file.size });
    }
    return results;
  }
}
```

### 问题 3：导出文件到本地

**问题描述**：
- 桌面模式可以直接写入文件系统
- 浏览器模式需要使用 `<a>` 标签下载或 File System Access API

**解决方案**：

```typescript
export async function exportImagesToDirectory(images: ImageItem[]): Promise<number> {
  if (isDesktopMode()) {
    // 桌面模式：使用 Tauri API 写入文件
    const dirPath = await openDirectoryDialog();
    for (const item of images) {
      const filePath = `${dirPath}/${item.name}`;
      await writeFile(filePath, data);
    }
  } else if (isFileSystemAccessSupported()) {
    // 浏览器模式（支持 File System Access API）：让用户选择目录
    const dirHandle = await window.showDirectoryPicker();
    for (const item of images) {
      const fileHandle = await dirHandle.getFileHandle(item.name, { create: true });
      const writable = await fileHandle.createWritable();
      await writable.write(blob);
      await writable.close();
    }
  } else {
    // 浏览器模式（不支持）：降级为逐个下载
    for (const item of images) {
      await downloadFile(item.url, item.name);
    }
  }
}
```

### 问题 4：用户取消 vs 真正错误

**问题描述**：
- 用户取消对话框不应显示错误
- 需要区分"取消"和"失败"

**解决方案**：

```typescript
export async function loadFilesFromDirectory(): Promise<{ files: FileDataResult[]; cancelled: boolean }> {
  try {
    const dirPath = await openDirectoryDialog();
    if (!dirPath) return { files: [], cancelled: true }; // 用户取消
    
    // 正常处理...
    return { files: results, cancelled: false };
  } catch (err) {
    console.error("加载失败:", err);
    throw err; // 真正的错误
  }
}

// 调用方处理
const { files, cancelled } = await loadFilesFromDirectory();
if (cancelled) return; // 静默返回
if (files.length === 0) {
  ElMessage.warning("没有找到文件");
}
```

### 问题 5：窗口控制（桌面模式）

**问题描述**：
- 需要自定义标题栏
- 需要实现最小化、最大化、关闭功能

**解决方案**：

1. 配置 `tauri.conf.json`：
```json
{
  "app": {
    "windows": [{
      "decorations": false
    }]
  }
}
```

2. 配置 `capabilities/default.json`：
```json
{
  "permissions": [
    "core:window:allow-minimize",
    "core:window:allow-maximize",
    "core:window:allow-toggle-maximize",
    "core:window:allow-close",
    "core:window:allow-is-maximized",
    "core:window:allow-start-dragging"
  ]
}
```

3. 实现自定义窗口控制：
```vue
<template>
  <el-header data-tauri-drag-region>
    <div class="window-controls">
      <button @click="minimizeWindow">最小化</button>
      <button @click="toggleMaximize">{{ isMaximized ? '还原' : '最大化' }}</button>
      <button @click="closeWindow">关闭</button>
    </div>
  </el-header>
</template>

<script setup>
const isMaximized = ref(false);

onMounted(async () => {
  if (isDesktopMode()) {
    const { getCurrentWindow } = await import("@tauri-apps/api/window");
    isMaximized.value = await getCurrentWindow().isMaximized();
  }
});

async function toggleMaximize() {
  const { getCurrentWindow } = await import("@tauri-apps/api/window");
  await getCurrentWindow().toggleMaximize();
  isMaximized.value = !isMaximized.value;
}
</script>
```

### 问题 6：TypeScript 类型声明

**问题描述**：
- 非标准 API（如 File System Access API）缺少类型声明
- 需要手动添加类型声明

**解决方案**：

```typescript
// src/utils/adapter.ts

// File System Access API 类型声明
interface FileSystemWritableFileStream extends WritableStream {
  write(data: Blob | string | BufferSource): Promise<void>;
  close(): Promise<void>;
}

interface FileSystemFileHandle {
  kind: "file";
  name: string;
  getFile(): Promise<File>;
  createWritable(): Promise<FileSystemWritableFileStream>;
}

interface FileSystemDirectoryHandle {
  kind: "directory";
  name: string;
  getFileHandle(name: string, options?: { create?: boolean }): Promise<FileSystemFileHandle>;
}

export function isFileSystemAccessSupported(): boolean {
  return typeof window !== "undefined" && "showDirectoryPicker" in window;
}
```

## 设置同步策略

### 从设置中读取配置

```typescript
// 在 store 中读取设置
function loadSettings() {
  const saved = localStorage.getItem("app-settings");
  if (saved) {
    const settings = JSON.parse(saved);
    updateParams({
      outputFormat: settings.defaultOutputFormat || params.value.outputFormat,
      blackBorderThreshold: settings.defaultBlackBorderThreshold ?? params.value.blackBorderThreshold,
    });
  }
}
```

### 在设置页面添加配置

```vue
<!-- Settings.vue -->
<el-form-item label="去黑边默认阈值">
  <el-slider v-model="settings.defaultBlackBorderThreshold" :min="0" :max="255" show-input />
</el-form-item>
```

## 错误处理最佳实践

1. **静默处理用户取消**：用户取消操作不应显示错误消息
2. **提供有用的错误信息**：错误消息应包含具体的失败原因
3. **降级策略**：不支持的功能应提供降级方案
4. **控制台日志**：在控制台记录详细错误信息便于调试

## 文件结构建议

```
src/
├── utils/
│   ├── adapter.ts          # 双模式适配层
│   ├── image-process.ts    # 图片处理（浏览器模式）
│   └── pdf-process.ts      # PDF处理（浏览器模式）
├── stores/
│   ├── image.ts            # 图片状态管理
│   └── pdf.ts              # PDF状态管理
├── views/
│   ├── ImageTool.vue       # 图片管理页面
│   ├── PdfTool.vue         # PDF管理页面
│   └── Settings.vue        # 设置页面
└── components/
    ├── ImageUploader.vue   # 图片上传组件
    └── pdf/
        └── PdfUploader.vue # PDF上传组件

src-tauri/
├── src/
│   └── commands/
│       ├── image.rs        # 图片处理（桌面模式）
│       └── file.rs         # 文件操作
├── capabilities/
│   └── default.json        # 权限配置
└── tauri.conf.json         # Tauri配置
```

## 常见陷阱

1. **不要在浏览器模式下导入 Tauri 模块**：使用动态导入
2. **不要假设文件系统可用**：检查 API 支持情况
3. **不要忽略用户取消**：区分取消和错误
4. **不要使用固定的文件路径**：使用对话框让用户选择
5. **不要忘记处理大文件**：使用流式处理避免内存溢出

## 总结

开发 Tauri + Vue 双模式应用的核心是：

1. **统一接口**：通过适配层提供一致的 API
2. **环境检测**：根据运行环境选择实现
3. **优雅降级**：不支持的功能提供替代方案
4. **类型安全**：为所有 API 添加类型声明
5. **用户体验**：正确处理取消、错误和进度提示
