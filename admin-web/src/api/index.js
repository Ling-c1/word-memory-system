import request from '@/utils/request'

/* ==================== 认证 ==================== */
export const adminLogin = (data) => request.post('/auth/admin/login', data)

/* ==================== 用户管理 ==================== */
export const getUserList = (params) => request.get('/admin/users', { params })
export const getUserDetail = (id) => request.get(`/admin/users/${id}`)
export const updateUserStatus = (id, status) =>
  request.put(`/admin/users/${id}/status`, null, { params: { status } })

/* ==================== 每日学习记录 ==================== */
export const getDailyLogs = (params) => request.get('/admin/study/daily', { params })

/**
 * 单个用户学习趋势（趋势图数据源）
 * @param {number} userId 用户ID
 * @param {number} days 统计天数：7 / 30
 */
export const getUserTrend = (userId, days = 7) =>
  request.get('/admin/study/trend', { params: { userId, days } })

export const getWordRecord = (userId, wordId) =>
  request.get('/admin/study/word', { params: { userId, wordId } })

/** 导出 Excel（返回 blob） */
export const exportDailyReport = (params) =>
  request.get('/admin/study/export', { params, responseType: 'blob' })

/* ==================== 看板 ==================== */
export const getDashboard = () => request.get('/admin/dashboard')
export const getPlatformTrend = (days = 30) =>
  request.get('/admin/dashboard/trend', { params: { days } })

/* ==================== 官方词库 ==================== */
export const getOfficialBooks = (params) => request.get('/admin/word-books', { params })
export const uploadOfficialBook = (formData) =>
  request.post('/admin/word-books/upload', formData, {
    headers: { 'Content-Type': 'multipart/form-data' }
  })
export const deleteOfficialBook = (id) => request.delete(`/admin/word-books/${id}`)

/* ==================== 【App 版本更新】发布管理 ==================== */
export const getAppVersions = () => request.get('/admin/app-versions')
export const saveAppVersion = (data) => request.post('/admin/app-versions', data)
export const deleteAppVersion = (id) => request.delete(`/admin/app-versions/${id}`)
