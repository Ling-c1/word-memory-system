<template>
  <div class="layout">
    <aside class="sidebar">
      <div class="logo">
        <div class="logo-mark">W</div>
        <span>单词记忆后台</span>
      </div>

      <el-menu :default-active="activeMenu" router class="side-menu" background-color="transparent"
               text-color="#a8b0c4" active-text-color="#ffffff">
        <el-menu-item v-for="item in menus" :key="item.path" :index="item.path">
          <el-icon><component :is="item.icon" /></el-icon>
          <span>{{ item.title }}</span>
        </el-menu-item>
      </el-menu>

      <div class="side-footer">v1.0 · 艾宾浩斯记忆</div>
    </aside>

    <div class="main">
      <header class="topbar">
        <div class="crumb">
          <el-breadcrumb separator="/">
            <el-breadcrumb-item>管理后台</el-breadcrumb-item>
            <el-breadcrumb-item>{{ route.meta.title }}</el-breadcrumb-item>
          </el-breadcrumb>
        </div>
        <div class="topbar-right">
          <span class="hello">{{ auth.info?.nickname || '管理员' }}</span>
          <el-dropdown @command="onCommand">
            <el-avatar :size="32" class="avatar">{{ (auth.info?.nickname || '管')[0] }}</el-avatar>
            <template #dropdown>
              <el-dropdown-menu>
                <el-dropdown-item command="logout">退出登录</el-dropdown-item>
              </el-dropdown-menu>
            </template>
          </el-dropdown>
        </div>
      </header>

      <main class="content">
        <router-view v-slot="{ Component }">
          <transition name="fade" mode="out-in">
            <component :is="Component" />
          </transition>
        </router-view>
      </main>
    </div>
  </div>
</template>

<script setup>
import { computed } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ElMessageBox, ElMessage } from 'element-plus'
import { useAuth } from '@/store/auth'

const route = useRoute()
const router = useRouter()
const { state: auth, logout } = useAuth()

const menus = [
  { path: '/dashboard', title: '数据看板', icon: 'DataLine' },
  { path: '/users', title: '用户管理', icon: 'User' },
  { path: '/study-logs', title: '学习记录', icon: 'Tickets' },
  { path: '/word-books', title: '官方词库', icon: 'Collection' },
  { path: '/app-versions', title: '版本发布', icon: 'UploadFilled' }
]

const activeMenu = computed(() => route.meta.activeMenu || route.path)

async function onCommand(cmd) {
  if (cmd !== 'logout') return
  await ElMessageBox.confirm('确定退出登录吗？', '提示', { type: 'warning' })
  logout()
  ElMessage.success('已退出登录')
  router.replace('/login')
}
</script>

<style scoped>
.layout {
  display: flex;
  height: 100vh;
  overflow: hidden;
}

.sidebar {
  width: 218px;
  flex-shrink: 0;
  background: #1c2333;
  display: flex;
  flex-direction: column;
  padding: 18px 12px;
}

.logo {
  display: flex;
  align-items: center;
  gap: 10px;
  color: #fff;
  font-size: 15px;
  font-weight: 600;
  padding: 4px 8px 20px;
}

.logo-mark {
  width: 30px;
  height: 30px;
  border-radius: 9px;
  background: linear-gradient(135deg, #4c7cf3, #7aa2ff);
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 16px;
}

.side-menu {
  border-right: none;
  flex: 1;
}

.side-menu :deep(.el-menu-item) {
  height: 44px;
  border-radius: 9px;
  margin-bottom: 4px;
  font-size: 14px;
}

.side-menu :deep(.el-menu-item:hover) {
  background: rgba(255, 255, 255, 0.07);
}

.side-menu :deep(.el-menu-item.is-active) {
  background: linear-gradient(90deg, #4c7cf3, #6f97ff);
  box-shadow: 0 6px 16px rgba(76, 124, 243, 0.35);
}

.side-footer {
  font-size: 11px;
  color: #5c657c;
  text-align: center;
  padding-top: 12px;
}

.main {
  flex: 1;
  display: flex;
  flex-direction: column;
  min-width: 0;
}

.topbar {
  height: 58px;
  flex-shrink: 0;
  background: #fff;
  border-bottom: 1px solid #eef0f5;
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 0 22px;
}

.topbar-right {
  display: flex;
  align-items: center;
  gap: 12px;
}

.hello {
  font-size: 13px;
  color: #5a6274;
}

.avatar {
  background: linear-gradient(135deg, #4c7cf3, #7aa2ff);
  cursor: pointer;
  font-size: 13px;
}

.content {
  flex: 1;
  overflow-y: auto;
}

.fade-enter-active,
.fade-leave-active {
  transition: opacity 0.18s ease;
}

.fade-enter-from,
.fade-leave-to {
  opacity: 0;
}
</style>
