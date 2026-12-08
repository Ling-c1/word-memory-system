import { reactive, computed } from 'vue'

/**
 * 轻量登录状态管理（不引入 pinia，保持依赖精简）
 */
const state = reactive({
  token: localStorage.getItem('admin_token') || '',
  info: JSON.parse(localStorage.getItem('admin_info') || 'null')
})

export function useAuth() {
  const isLogin = computed(() => !!state.token)

  function setLogin(data) {
    state.token = data.token
    state.info = {
      userId: data.userId,
      nickname: data.nickname,
      phone: data.phone,
      avatar: data.avatar,
      role: data.role
    }
    localStorage.setItem('admin_token', data.token)
    localStorage.setItem('admin_info', JSON.stringify(state.info))
  }

  function logout() {
    state.token = ''
    state.info = null
    localStorage.removeItem('admin_token')
    localStorage.removeItem('admin_info')
  }

  return { state, isLogin, setLogin, logout }
}
