<template>
  <div class="login-page">
    <div class="login-glow glow-a"></div>
    <div class="login-glow glow-b"></div>

    <div class="login-card">
      <div class="brand">
        <div class="brand-logo">W</div>
        <div>
          <h1>单词记忆系统</h1>
          <p>运营管理后台 · Vocabulary Admin</p>
        </div>
      </div>

      <el-form ref="formRef" :model="form" :rules="rules" size="large" @keyup.enter="submit">
        <el-form-item prop="account">
          <el-input v-model="form.account" placeholder="管理员手机号" :prefix-icon="Iphone" />
        </el-form-item>
        <el-form-item prop="password">
          <el-input v-model="form.password" type="password" show-password placeholder="登录密码" :prefix-icon="Lock" />
        </el-form-item>
        <el-button type="primary" class="login-btn" :loading="loading" @click="submit">登 录</el-button>
      </el-form>

      <p class="tips">仅超级管理员可登录，无注册入口</p>
      <p class="demo">忘记密码请在服务器执行 set-admin-password.sh 重置</p>
    </div>
  </div>
</template>

<script setup>
import { ref, reactive } from 'vue'
import { useRouter, useRoute } from 'vue-router'
import { ElMessage } from 'element-plus'
import { Iphone, Lock } from '@element-plus/icons-vue'
import { adminLogin } from '@/api'
import { useAuth } from '@/store/auth'

const router = useRouter()
const route = useRoute()
const { setLogin } = useAuth()

const formRef = ref()
const loading = ref(false)
// 账号记住上次登录用的，密码一律留空：预填演示密码会让人以为「密码被人改过」
const form = reactive({
  account: localStorage.getItem('admin_last_account') || '',
  password: '',
  type: 'password'
})

const rules = {
  account: [{ required: true, message: '请输入管理员手机号', trigger: 'blur' }],
  password: [{ required: true, message: '请输入登录密码', trigger: 'blur' }]
}

async function submit() {
  await formRef.value.validate()
  loading.value = true
  try {
    const data = await adminLogin(form)
    setLogin(data)
    localStorage.setItem('admin_last_account', form.account)
    ElMessage.success('登录成功')
    router.replace(route.query.redirect || '/dashboard')
  } catch (e) {
    // 错误提示由 axios 拦截器统一处理
  } finally {
    loading.value = false
  }
}
</script>

<style scoped>
.login-page {
  position: relative;
  height: 100vh;
  display: flex;
  align-items: center;
  justify-content: center;
  background: radial-gradient(circle at 20% 20%, #eef3ff 0%, #f7f9fd 45%, #eef1f8 100%);
  overflow: hidden;
}

.login-glow {
  position: absolute;
  border-radius: 50%;
  filter: blur(70px);
  opacity: 0.55;
}

.glow-a {
  width: 420px;
  height: 420px;
  background: #c9d9ff;
  top: -120px;
  left: -80px;
}

.glow-b {
  width: 360px;
  height: 360px;
  background: #d8f0e6;
  bottom: -140px;
  right: -60px;
}

.login-card {
  position: relative;
  width: 400px;
  padding: 38px 36px 28px;
  border-radius: 18px;
  background: rgba(255, 255, 255, 0.92);
  backdrop-filter: blur(10px);
  box-shadow: 0 20px 50px rgba(31, 45, 90, 0.12);
}

.brand {
  display: flex;
  align-items: center;
  gap: 14px;
  margin-bottom: 28px;
}

.brand-logo {
  width: 46px;
  height: 46px;
  border-radius: 13px;
  background: linear-gradient(135deg, #4c7cf3, #7aa2ff);
  color: #fff;
  font-size: 24px;
  font-weight: 700;
  display: flex;
  align-items: center;
  justify-content: center;
}

.brand h1 {
  font-size: 19px;
  margin: 0;
}

.brand p {
  margin: 4px 0 0;
  font-size: 12px;
  color: #8b93a7;
  letter-spacing: 0.4px;
}

.login-btn {
  width: 100%;
  height: 44px;
  border-radius: 10px;
  font-size: 15px;
  letter-spacing: 4px;
}

.tips {
  text-align: center;
  font-size: 12px;
  color: #a2a9ba;
  margin: 18px 0 4px;
}

.demo {
  text-align: center;
  font-size: 12px;
  color: #b9c0d0;
  margin: 0;
}
</style>
