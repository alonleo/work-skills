/**
 * 代理 SplashActivity — 解决渠道 SDK 布局资源缺失导致的闪退
 * 当渠道 SDK 的 SplashActivity.setContentView() 引用了不存在的资源 ID 时，
 * 使用此代理 Activity 跳过错误的布局加载，直接进入游戏主界面。
 *
 * 使用方式：
 * 1. 将此文件添加到 app/src/main/java/com/your/package/
 * 2. 在 AndroidManifest.xml 中将此 Activity 设为启动 Activity
 */
package com.your.package;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;

public class ProxySplashActivity extends Activity {
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        // 直接跳转到主 Activity
        Intent intent = new Intent(this, com.fakerandroid.boot.FakerActivity.class);
        startActivity(intent);
        finish();
    }
}
