import axios from 'axios'
import { ElMessage } from 'element-plus'
import router from '@/router'

/**
 * axios 实例
 * - 自动携带 token
 * - 统一解包后端 Result 结构
 * - 401 自动跳回登录页
 */
const service = axios.create({
  baseURL: '/api',
  timeout: 20000
})

service.interceptors.request.use(
  (config) => {
    const token = localStorage.getItem('admin_token')
    if (token) {
      config.headers.Authorization = `Bearer ${token}`
    }
    return config
  },
  (error) => Promise.reject(error)
)

service.interceptors.response.use(
  (response) => {
    // 文件流（Excel 导出）直接返回原始数据
    if (response.config.responseType === 'blob') {
      return response.data
    }
    const res = response.data
    if (res.code === 200) {
      return res.data
    }
    if (res.code === 401) {
      handleUnauthorized()
      return Promise.reject(new Error(res.msg))
    }
    ElMessage.error(res.msg || '请求失败')
    return Promise.reject(new Error(res.msg || '请求失败'))
  },
  (error) => {
    if (error.response?.status === 401) {
      handleUnauthorized()
    } else {
      ElMessage.error(error.message || '网络异常，请稍后重试')
    }
    return Promise.reject(error)
  }
)

function handleUnauthorized() {
  ElMessage.warning('登录已过期，请重新登录')
  localStorage.removeItem('admin_token')
  localStorage.removeItem('admin_info')
  router.replace('/login')
}

export default service
