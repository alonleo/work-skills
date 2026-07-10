# 全栈项目构建指南

## 适用场景

当需要从零构建包含以下组件的全栈项目时使用本技能：
- Java SpringBoot 后端服务
- Vue + TypeScript 前端应用
- C# WPF 桌面应用

## 技术栈规范

### 后端技术栈
- **框架**: Spring Boot 2.7.x
- **ORM**: MyBatis-Plus 3.5.x
- **数据库**: MySQL 8.0
- **连接池**: Druid
- **安全**: Spring Security + JWT
- **文档**: Knife4j (Swagger)
- **构建**: Maven

### 前端技术栈
- **框架**: Vue 3.x (Composition API)
- **构建工具**: Vite 5.x
- **语言**: TypeScript 5.x
- **UI框架**: Element Plus
- **状态管理**: Pinia
- **路由**: Vue Router 4.x
- **HTTP客户端**: Axios

### 桌面端技术栈
- **框架**: .NET 6 WPF
- **架构模式**: MVVM
- **工具包**: CommunityToolkit.Mvvm
- **UI框架**: MaterialDesign
- **依赖注入**: Microsoft.Extensions.DependencyInjection

## 项目结构模板

```
project-name/
├── backend/                    # 后端服务
│   ├── src/main/java/com/company/project/
│   │   ├── controller/         # REST控制器
│   │   ├── service/            # 业务逻辑
│   │   │   └── impl/           # 服务实现
│   │   ├── mapper/             # MyBatis映射器
│   │   ├── entity/             # 实体类
│   │   ├── config/             # 配置类
│   │   ├── security/           # 安全认证
│   │   └── util/               # 工具类
│   ├── src/main/resources/
│   │   ├── application.yml     # 应用配置
│   │   └── mapper/             # MyBatis XML
│   └── pom.xml
│
├── frontend/                   # 前端应用
│   ├── src/
│   │   ├── api/                # API接口
│   │   ├── assets/             # 静态资源
│   │   ├── components/         # 公共组件
│   │   ├── layouts/            # 布局组件
│   │   ├── router/             # 路由配置
│   │   ├── stores/             # 状态管理
│   │   ├── types/              # TypeScript类型
│   │   └── views/              # 页面视图
│   ├── package.json
│   └── vite.config.ts
│
├── desktop/                    # 桌面应用
│   └── ProjectName.Desktop/
│       ├── ViewModels/         # 视图模型
│       ├── Views/              # 视图
│       ├── Models/             # 数据模型
│       ├── Services/           # 服务
│       └── *.csproj
│
├── docs/                       # 项目文档
├── scripts/                    # 脚本文件
└── README.md
```

## 构建流程

### 阶段1: 需求分析与设计
1. 分析业务需求，确定功能模块
2. 设计数据库表结构
3. 设计API接口规范
4. 划分系统角色和权限

### 阶段2: 后端开发
1. 创建SpringBoot项目骨架
2. 配置MyBatis-Plus和数据库连接
3. 实现实体类和Mapper
4. 实现用户认证和权限系统
5. 实现业务模块CRUD接口
6. 配置Swagger文档

### 阶段3: 前端开发
1. 创建Vue项目骨架
2. 配置Vite、TypeScript、Element Plus
3. 实现路由和状态管理
4. 实现API调用层
5. 实现页面组件
6. 实现权限控制

### 阶段4: 桌面端开发
1. 创建WPF项目骨架
2. 配置MVVM框架和依赖注入
3. 实现Model和ViewModel
4. 实现View和数据绑定
5. 实现API调用服务

### 阶段5: 测试与部署
1. 编写单元测试
2. 编写集成测试
3. 创建部署脚本
4. 编写项目文档

## 关键代码模板

### 后端统一响应类
```java
@Data
public class Result<T> {
    private int code;
    private String message;
    private T data;
    
    public static <T> Result<T> success(T data) { ... }
    public static <T> Result<T> error(String message) { ... }
}
```

### 前端API封装
```typescript
const api = axios.create({
  baseURL: '/api',
  timeout: 10000,
})

api.interceptors.request.use(config => {
  const token = localStorage.getItem('token')
  if (token) {
    config.headers.Authorization = `Bearer ${token}`
  }
  return config
})
```

### 桌面端ViewModel基类
```csharp
public abstract class ViewModelBase : ObservableObject
{
    private bool _isBusy;
    public bool IsBusy { get => _isBusy; set => SetProperty(ref _isBusy, value); }
    
    private string _title = string.Empty;
    public string Title { get => _title; set => SetProperty(ref _title, value); }
}
```

## 注意事项

1. **数据库设计**
   - 所有表必须包含逻辑删除字段
   - 必须包含创建时间和更新时间
   - 使用UTF-8字符集

2. **后端开发**
   - 遵循RESTful API设计规范
   - 使用统一异常处理
   - 使用JWT进行身份认证
   - 接口必须有Swagger注解

3. **前端开发**
   - 使用Composition API
   - 所有API调用需要类型定义
   - 使用Pinia管理全局状态
   - 路由需要权限控制

4. **桌面端开发**
   - 严格遵循MVVM模式
   - 使用依赖注入管理服务
   - 使用CommunityToolkit.Mvvm简化代码
   - 异步操作需要正确处理

## 常见问题解决

1. **跨域问题**: 后端配置CorsFilter，前端配置Vite代理
2. **认证失败**: 检查JWT token是否过期，Authorization头格式是否正确
3. **数据库连接**: 检查MySQL服务是否启动，连接参数是否正确
4. **构建失败**: 检查依赖版本兼容性，清理缓存重新构建

## 维护建议

1. 定期更新依赖版本
2. 添加完善的日志记录
3. 编写详细的API文档
4. 建立代码审查机制
5. 使用Git进行版本控制