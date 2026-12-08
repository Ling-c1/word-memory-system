# -*- coding: utf-8 -*-
"""校验桌面快捷方式的配置是否正确"""
import os
import win32com.client

lnk = os.path.join(os.environ["USERPROFILE"], "Desktop", "单词记忆管理后台.lnk")
ws = win32com.client.Dispatch("WScript.Shell")
sc = ws.CreateShortcut(lnk)

print("快捷方式文件 :", lnk)
print("文件存在     :", os.path.exists(lnk))
print("目标程序     :", sc.TargetPath)
print("目标存在     :", os.path.exists(sc.TargetPath))
print("启动参数     :", sc.Arguments)
print("图标文件     :", sc.IconLocation)
print("图标存在     :", os.path.exists(sc.IconLocation.split(",")[0]))
print("描述         :", sc.Description)
