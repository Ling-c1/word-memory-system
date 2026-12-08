<template>
  <div class="page-container" v-loading="loading">
    <!-- 顶部：用户信息 -->
    <div class="section-card user-head">
      <div class="head-left">
        <el-button :icon="ArrowLeft" circle plain @click="router.back()" />
        <div class="avatar">{{ (info.nickname || info.phone || 'U')[0] }}</div>
        <div class="head-meta">
          <div class="name-line">
            <h2>{{ info.nickname || '未命名用户' }}</h2>
            <el-tag :type="info.status === 1 ? 'success' : 'danger'" size="small" effect="light">
              {{ info.status === 1 ? '正常' : '已禁用' }}
            </el-tag>
          </div>
          <p class="text-muted">
            ID {{ info.id }} · {{ info.phone }} · 注册于 {{ formatTime(info.createTime) }}
          </p>
        </div>
      </div>
      <div class="head-actions">
        <el-button :icon="Download" @click="exportReport">导出报表</el-button>
        <el-button v-if="info.status === 1" type="danger" plain @click="toggleStatus(0)">禁用账号</el-button>
        <el-button v-else type="success" plain @click="toggleStatus(1)">启用账号</el-button>
      </div>
    </div>

    <!-- 汇总指标 -->
    <div class="stat-grid">
      <div class="stat-card">
        <div class="stat-label">累计学习天数</div>
        <div class="stat-value">{{ info.studyDays || 0 }}<span class="stat-unit">天</span></div>
      </div>
      <div class="stat-card">
        <div class="stat-label">累计记忆次数</div>
        <div class="stat-value">{{ info.totalReviewTimes || 0 }}<span class="stat-unit">次</span></div>
      </div>
      <div class="stat-card">
        <div class="stat-label">累计新学单词</div>
        <div class="stat-value">{{ info.totalNewWords || 0 }}<span class="stat-unit">个</span></div>
      </div>
      <div class="stat-card">
        <div class="stat-label">生词本词数</div>
        <div class="stat-value">{{ info.notebookCount || 0 }}<span class="stat-unit">个</span></div>
      </div>
      <div class="stat-card">
        <div class="stat-label">最近学习日期</div>
        <div class="stat-value date">{{ info.lastStudyDate || '暂无记录' }}</div>
      </div>
    </div>

    <!-- 学习趋势（ECharts） -->
    <div class="section-card trend-card">
      <div class="section-header">
        <div>
          <div class="section-title">学习趋势</div>
          <p class="page-desc">
            数据来源：每日学习日志（daily_study_log）· 统计区间 {{ trendRangeLabel }}
          </p>
        </div>
        <el-radio-group v-model="days" size="default" @change="fetchTrend">
          <el-radio-button :value="7">近 7 天</el-radio-button>
          <el-radio-button :value="30">近 30 天</el-radio-button>
        </el-radio-group>
      </div>

      <div class="trend-summary">
        <div class="sum-item">
          <span class="dot blue"></span>
          <span class="text-muted">区间新词</span>
          <b>{{ trend.totalNewWords || 0 }}</b>
        </div>
        <div class="sum-item">
          <span class="dot teal"></span>
          <span class="text-muted">区间复习单词</span>
          <b>{{ trend.totalReviewWords || 0 }}</b>
        </div>
        <div class="sum-item">
          <span class="dot amber"></span>
          <span class="text-muted">区间记忆次数</span>
          <b>{{ trend.totalReviewTimes || 0 }}</b>
        </div>
        <div class="sum-item">
          <span class="dot gray"></span>
          <span class="text-muted">日均记忆</span>
          <b>{{ trend.avgDailyTimes || 0 }}</b>
        </div>
        <div class="sum-item">
          <span class="dot gray"></span>
          <span class="text-muted">有效学习天数</span>
          <b>{{ trend.activeDays || 0 }} / {{ trend.days || days }}</b>
        </div>
      </div>

      <div v-loading="trendLoading" class="chart-wrap">
        <TrendChart :dates="trend.dates || []" :new-word-counts="trend.newWordCounts || []"
                    :review-word-counts="trend.reviewWordCounts || []" :review-times="trend.reviewTimes || []" />
        <div v-if="!trendLoading && trend.activeDays === 0" class="chart-empty">
          <el-icon :size="26"><DataLine /></el-icon>
          <p>该区间内暂无学习记录</p>
        </div>
      </div>
    </div>

    <!-- 每日明细 -->
    <div class="section-card">
      <div class="section-header">
        <div class="section-title">每日学习明细</div>
        <span class="text-muted">共 {{ logTotal }} 条记录</span>
      </div>
      <el-table :data="logs" stripe size="default" empty-text="暂无学习记录">
        <el-table-column prop="studyDate" label="日期" width="130" />
        <el-table-column prop="newWordCount" label="新增新词数" width="120" align="center" />
        <el-table-column label="当日复习目标" width="130" align="center">
          <template #default="{ row }">
            <span v-if="row.targetReviewCount > 0" class="target-count">{{ row.targetReviewCount }}</span>
            <span v-else class="text-muted">未设置</span>
          </template>
        </el-table-column>
        <el-table-column prop="reviewWordCount" label="实际完成复习" width="130" align="center" />
        <el-table-column label="新增生词" width="110" align="center">
          <template #default="{ row }">
            <span v-if="row.newNotebookCount > 0" class="notebook-count">{{ row.newNotebookCount }}</span>
            <span v-else class="text-muted">0</span>
          </template>
        </el-table-column>
        <el-table-column prop="reviewTimes" label="总复习次数" width="120" align="center" />
        <el-table-column label="完成状态" width="110" align="center">
          <template #default="{ row }">
            <el-tag :type="row.finishStatus === 1 ? 'success' : 'info'" size="small" effect="light">
              {{ row.finishStatus === 1 ? '已完成' : '未完成' }}
            </el-tag>
          </template>
        </el-table-column>
        <el-table-column label="记忆强度" min-width="180">
          <template #default="{ row }">
            <el-progress :percentage="intensity(row)" :stroke-width="8"
                         :color="intensity(row) >= 60 ? '#4c7cf3' : '#f6b73c'" />
          </template>
        </el-table-column>
      </el-table>
      <div class="pager">
        <el-pagination background layout="prev, pager, next, total" :total="logTotal"
                       :page-size="logQuery.size" :current-page="logQuery.page"
                       @current-change="onPageChange" />
      </div>
    </div>
  </div>
</template>

<script setup>
import { computed, onMounted, reactive, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ElMessage, ElMessageBox } from 'element-plus'
import { ArrowLeft, Download, DataLine } from '@element-plus/icons-vue'
import dayjs from 'dayjs'
import TrendChart from '@/components/TrendChart.vue'
import { getUserDetail, getUserTrend, getDailyLogs, updateUserStatus, exportDailyReport } from '@/api'

const route = useRoute()
const router = useRouter()
const userId = Number(route.params.id)

const loading = ref(false)
const info = reactive({})

const days = ref(7)
const trendLoading = ref(false)
const trend = reactive({ dates: [], newWordCounts: [], reviewWordCounts: [], reviewTimes: [], activeDays: 0 })

const logs = ref([])
const logTotal = ref(0)
const logQuery = reactive({ page: 1, size: 10 })

const trendRangeLabel = computed(() => `近 ${trend.days || days.value} 天（${rangeText()}）`)

function rangeText() {
  const end = dayjs()
  const start = end.subtract((trend.days || days.value) - 1, 'day')
  return `${start.format('MM-DD')} ~ ${end.format('MM-DD')}`
}

function formatTime(t) {
  return t ? dayjs(t).format('YYYY-MM-DD HH:mm') : '-'
}

/** 记忆强度：以区间内单日最高记忆次数为基准换算百分比 */
function intensity(row) {
  const max = Math.max(...(trend.reviewTimes || [0]), 1)
  return Math.min(100, Math.round(((row.reviewTimes || 0) / max) * 100))
}

async function fetchUser() {
  const data = await getUserDetail(userId)
  Object.assign(info, data)
}

/**
 * 拉取学习趋势：复用后端 /admin/study/trend（数据来自 daily_study_log，未改表结构）
 */
async function fetchTrend() {
  trendLoading.value = true
  try {
    const data = await getUserTrend(userId, days.value)
    Object.assign(trend, data)
  } finally {
    trendLoading.value = false
  }
}

async function fetchLogs() {
  const data = await getDailyLogs({ userId, page: logQuery.page, size: logQuery.size })
  logs.value = data.records || []
  logTotal.value = data.total || 0
}

function onPageChange(page) {
  logQuery.page = page
  fetchLogs()
}

async function toggleStatus(status) {
  const action = status === 1 ? '启用' : '禁用'
  await ElMessageBox.confirm(`确定${action}该账号吗？`, '提示', { type: 'warning' })
  await updateUserStatus(userId, status)
  info.status = status
  ElMessage.success(`${action}成功`)
}

async function exportReport() {
  const blob = await exportDailyReport({ userId })
  const url = window.URL.createObjectURL(new Blob([blob]))
  const a = document.createElement('a')
  a.href = url
  a.download = `用户${userId}_每日学习报表.xlsx`
  a.click()
  window.URL.revokeObjectURL(url)
  ElMessage.success('报表已导出')
}

onMounted(async () => {
  loading.value = true
  try {
    await Promise.all([fetchUser(), fetchTrend(), fetchLogs()])
  } finally {
    loading.value = false
  }
})
</script>

<style scoped>
.user-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  flex-wrap: wrap;
  margin-bottom: 16px;
}

.head-left {
  display: flex;
  align-items: center;
  gap: 14px;
}

.avatar {
  width: 46px;
  height: 46px;
  border-radius: 13px;
  background: linear-gradient(135deg, #4c7cf3, #7aa2ff);
  color: #fff;
  font-size: 19px;
  font-weight: 600;
  display: flex;
  align-items: center;
  justify-content: center;
}

.name-line {
  display: flex;
  align-items: center;
  gap: 10px;
}

.name-line h2 {
  font-size: 18px;
  margin: 0;
}

.head-meta p {
  margin: 5px 0 0;
}

.head-actions {
  display: flex;
  gap: 8px;
}

.stat-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(180px, 1fr));
  gap: 14px;
  margin-bottom: 16px;
}

.stat-value.date {
  font-size: 19px;
  padding-top: 6px;
}

.trend-card {
  margin-bottom: 16px;
}

.trend-summary {
  display: flex;
  flex-wrap: wrap;
  gap: 26px;
  padding: 10px 2px 16px;
  border-bottom: 1px dashed #eef0f5;
  margin-bottom: 8px;
}

.sum-item {
  display: flex;
  align-items: center;
  gap: 7px;
  font-size: 13px;
}

.sum-item b {
  font-size: 16px;
  color: #1f2430;
}

.dot {
  width: 7px;
  height: 7px;
  border-radius: 50%;
}

.dot.blue {
  background: #4c7cf3;
}

.dot.teal {
  background: #3fb6a8;
}

.dot.amber {
  background: #f6b73c;
}

.dot.gray {
  background: #c3c9d8;
}

.chart-wrap {
  position: relative;
  min-height: 340px;
}

.chart-empty {
  position: absolute;
  inset: 52px 0 0;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 6px;
  color: #b3bacb;
  font-size: 13px;
  pointer-events: none;
}

.pager {
  display: flex;
  justify-content: flex-end;
  margin-top: 14px;
}

/* 当日复习目标：与"实际完成复习"分开展示，目标值用橙色强调 */
.target-count {
  display: inline-block;
  min-width: 34px;
  padding: 1px 8px;
  border-radius: 10px;
  background: rgba(246, 183, 60, 0.14);
  color: #d18b00;
  font-weight: 600;
}

/* 【生词本模块】新增生词数 */
.notebook-count {
  display: inline-block;
  min-width: 30px;
  padding: 1px 8px;
  border-radius: 10px;
  background: rgba(63, 182, 168, 0.14);
  color: #2b8d82;
  font-weight: 600;
}
</style>
