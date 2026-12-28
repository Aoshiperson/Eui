# MailPost 1.0.20

将整个 `MailPost` 文件夹安装到 Emberveil / Unreal Azeroth 客户端的 `Interface/AddOns` 目录下。

预期目录结构：

```text
Interface/AddOns/MailPost/MailPost.toc
```

安装或更新前请完全关闭客户端。默认情况下，**全部收取** 会保留空信件，除非勾选 **删除空信**。

为保证安全，货到付款（COD）每次仅支持发送 1 组物品（因为每组物品都会作为单独一封邮件发出）。

按 `Esc` 可逐层关闭窗口（确认弹窗 → 背包/收件人选择器 → 读信界面 → 邮箱主窗口，仅在显示时动态注册，不会阻塞游戏菜单），也可点击右上角红色 **X** 关闭。

在背包选择器中支持 **Shift+点击** 一键添加背包内所有未锁定的同名物品堆叠。

常用命令：
- `/mailpost` 或 `/mpost` - 在打开的邮箱处显示 MailPost
- `/mailpost help` - 查看全部命令
- `/mailpost reset` - 重置窗口位置与缩放
- `/mailpost scale 0.45-1.25` - 调整窗口缩放
- `/mailpost native` - 切换回原生邮箱界面
- `/mailpost stop` - 停止当前批处理任务
- `/mailpost debug` - 查看本次会话的邮件事件日志
