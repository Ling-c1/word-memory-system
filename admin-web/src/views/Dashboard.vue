<template>
  <div class="page-container" v-loading="loading">
    <div class="hero">
      <div>
        <h2>数据看板</h2>
        <p>平台用户与背诵数据总览 · {{ today }}</p>
      </div>
      <el-button :icon="Refresh" plain @click="loadAll">刷新数据</el-button>
    </div>

    <div class="stat-grid">
      <div class="stat-card tint-blue">
        <div class="stat-label">平台总用户数</div>
        <div class="stat-value">{{ stats.totalUsers || 0 }}<span class="stat-unit">人</span></div>
      </div>
      <div class="stat-card tint-green">
        <div class="stat-label">当日活跃用户</div>
        <div class="stat-value">{{ stats.todayActiveUsers || 0 }}<span class="stat-unit">人</span></div>
      </div>
      <div class="stat-card tint-amber">
        <div class="stat-label">平台总背诵次数</div>
        <div class="stat-value">{{ stats.totalReviewTimes || 0 }}<span class="stat-unit">次</span></div>
      </div>
      <div class="stat-card tint-purple">
        <div class="stat-label">今日背诵次数</div>
        <div class="stat-value">{{ stats.todayReviewTimes || 0 }}<span class="stat-unit">次</span></div>
      </div>
    </div>

    <div class="section-card chart-card">
      <div class="section-header">
        <div>
          <div class="section-title">平台背诵次数趋势</div>
          <p class="page-desc">全部用户每日记忆次数汇总</p>
        </div>
        <el-radio-group v-model="days" size="default" @change="loadTrend">
          <el-radio-button :value="7">近 7 天</el-radio-button>
          <el-radio-button :value="30">近 30 天</el-radio-button>
        </el-radio-group>
      </div>
      <TrendChart :dates="trend.dates || []" :new-word-counts="trend.newWordCounts || []"
                  :review-word-counts="trend.reviewWordCounts || []" :review-times="trend.reviewTimes || []"
                  :height="320" />
    </div>

    <div class="quick-grid">
      <div class="section-card quick" @click="router.push('/users')">
        <el-icon :size="20" color="#4c7cf3"><User /></el-icon>
        <div>
          <div class="q-title">用户管理</div>
          <div class="text-muted">查看用户每日记忆统计</div>
        </div>
      </div>
      <div class="section-card quick" @click="router.push('/word-books')">
        <el-icon :size="20" color="#f6b73c"><Collection /></el-icon>
        <div>
          <div class="q-title">官方词库</div>
          <div class="text-muted">批量上传高考 / 四六级 / 考研词本</div>
        </div>
      </div>
      <div class="section-card quick" @click="router.push('/study-logs')">
        <el-icon :size="20" color="#3fb6a8"><Tickets /></el-icon>
        <div>
          <div class="q-title">学习记录</div>
          <div class="text-muted">按用户与日期查询并导出报表</div>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { onMounted, reactive, ref } from 'vue'
import { useRouter } from 'vue-router'
import dayjs from 'dayjs'
import { Refresh, User, Collection, Tickets } from '@element-plus/icons-vue'
import TrendChart from '@/components/TrendChart.vue'
import { getDashboard, getPlatformTrend } from '@/api'

const router = useRouter()
const loading = ref(false)
const stats = reactive({})
const trend = reactive({ dates: [], newWordCounts: [], reviewWordCounts: [], reviewTimes: [] })
const days = ref(30)
const today = dayjs().format('YYYY年MM月DD日')

async function loadStats() {
  Object.assign(stats, await getDashboard())
}

async function loadTrend() {
  Object.assign(trend, await getPlatformTrend(days.value))
}

async function loadAll() {
  loading.value = true
  try {
    await Promise.all([loadStats(), loadTrend()])
  } finally {
    loading.value = false
  }
}

onMounted(loadAll)
</script>

<style scoped>
.hero {
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin-bottom: 16px;
}

.hero h2 {
  margin: 0;
  font-size: 21px;
}

.hero p {
  margin: 5px 0 0;
  font-size: 13px;
  color: #8b93a7;
}

.stat-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
  gap: 14px;
  margin-bottom: 16px;
}

.stat-card {
  position: relative;
  overflow: hidden;
}

.stat-card::after {
  content: '';
  position: absolute;
  width: 90px;
  height: 90px;
  border-radius: 50%;
  right: -30px;
  top: -30px;
  opacity: 0.16;
}

.tint-blue::after {
  background: #4c7cf3;
}

.tint-green::after {
  background: #3fb6a8;
}

.tint-amber::after {
  background: #f6b73c;
}

.tint-purple::after {
  background: #8b6cf3;
}

.chart-card {
  margin-bottom: 16px;
}

.quick-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(240px, 1fr));
  gap: 14px;
}

.quick {
  display: flex;
  align-items: center;
  gap: 12px;
  cursor: pointer;
  transition: transform 0.16s ease, box-shadow 0.16s ease;
}

.quick:hover {
  transform: translateY(-2px);
  box-shadow: 0 8px 20px rgba(31, 45, 90, 0.08);
}

.q-title {
  font-size: 14px;
  font-weight: 600;
  margin-bottom: 4px;
}
</style>
