import { createRouter, createWebHistory } from 'vue-router'

/**
 * 路由表 + 全局守卫
 * 只有携带 admin_token 才能进入管理页面，未登录一律跳登录页
 */
const routes = [
  {
    path: '/login',
    name: 'Login',
    component: () => import('@/views/Login.vue'),
    meta: { public: true, title: '管理员登录' }
  },
  {
    path: '/',
    component: () => import('@/layout/AdminLayout.vue'),
    redirect: '/dashboard',
    children: [
      {
        path: 'dashboard',
        name: 'Dashboard',
        component: () => import('@/views/Dashboard.vue'),
        meta: { title: '数据看板', icon: 'DataLine' }
      },
      {
        path: 'users',
        name: 'Users',
        component: () => import('@/views/Users.vue'),
        meta: { title: '用户管理', icon: 'User' }
      },
      {
        path: 'users/:id',
        name: 'UserDetail',
        component: () => import('@/views/UserDetail.vue'),
        meta: { title: '用户详情', activeMenu: '/users', hidden: true }
      },
      {
        path: 'study-logs',
        name: 'StudyLogs',
        component: () => import('@/views/StudyLogs.vue'),
        meta: { title: '学习记录', icon: 'Tickets' }
      },
      {
        path: 'word-books',
        name: 'WordBooks',
        component: () => import('@/views/WordBooks.vue'),
        meta: { title: '官方词库', icon: 'Collection' }
      },
      {
        // 【App 版本更新】发布新版本后客户端启动即可收到更新提示
        path: 'app-versions',
        name: 'AppVersions',
        component: () => import('@/views/AppVersions.vue'),
        meta: { title: '版本发布', icon: 'UploadFilled' }
      }
    ]
  },
  {
    path: '/:pathMatch(.*)*',
    redirect: '/dashboard'
  }
]

const router = createRouter({
  history: createWebHistory(),
  routes
})

router.beforeEach((to) => {
  const token = localStorage.getItem('admin_token')
  if (to.meta.public) {
    // 已登录再访问登录页，直接回看板
    if (token && to.path === '/login') return '/dashboard'
    return true
  }
  if (!token) {
    return { path: '/login', query: { redirect: to.fullPath } }
  }
  return true
})

router.afterEach((to) => {
  document.title = to.meta.title ? `${to.meta.title} · 单词记忆系统后台` : '单词记忆系统后台'
})

export default router
