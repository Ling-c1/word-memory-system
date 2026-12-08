<template>
  <div class="page-container">
    <div class="section-card">
      <div class="section-header">
        <div>
          <h2 class="page-title">学习记录</h2>
          <p class="page-desc">按用户与日期查询每日记忆流水，可导出 Excel 报表</p>
        </div>
        <el-button type="primary" plain :icon="Download" @click="exportExcel">导出报表</el-button>
      </div>

      <el-form :inline="true" class="filter-form">
        <el-form-item label="用户ID">
          <el-input v-model="query.userId" placeholder="全部用户" clearable style="width: 140px" />
        </el-form-item>
        <el-form-item label="日期范围">
          <el-date-picker v-model="dateRange" type="daterange" value-format="YYYY-MM-DD"
                          start-placeholder="开始日期" end-placeholder="结束日期" style="width: 260px" />
        </el-form-item>
        <el-form-item>
          <el-button type="primary" :icon="Search" @click="search">查询</el-button>
          <el-button @click="reset">重置</el-button>
        </el-form-item>
      </el-form>

      <el-table v-loading="loading" :data="list" stripe size="default" empty-text="暂无学习记录">
        <el-table-column label="用户" min-width="170">
          <template #default="{ row }">
            <el-link type="primary" :underline="false" @click="goUser(row.userId)">
              {{ row.nickname || '未命名' }}
            </el-link>
            <div class="text-muted">{{ row.phone }}</div>
          </template>
        </el-table-column>
        <el-table-column prop="studyDate" label="日期" width="130" />
        <el-table-column prop="newWordCount" label="新增新词数" width="120" align="center" />
        <el-table-column label="当日复习目标" width="130" align="center">
          <template #default="{ row }">
            <span v-if="row.targetReviewCount > 0" class="target-count">{{ row.targetReviewCount }}</span>
            <span v-else class="text-muted">未设置</span>
          </template>
        </el-table-column>
        <el-table-column prop="reviewWordCount" label="实际完成复习" width="130" align="center" />
        <el-table-column label="新增生词" width="120" align="center">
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
        <el-table-column label="操作" width="130" align="right">
          <template #default="{ row }">
            <el-button link type="primary" @click="goUser(row.userId)">学习趋势</el-button>
          </template>
        </el-table-column>
      </el-table>

      <div class="pager">
        <el-pagination background layout="total, prev, pager, next, sizes" :total="total"
                       v-model:current-page="query.page" v-model:page-size="query.size"
                       :page-sizes="[10, 20, 50]" @current-change="fetchList" @size-change="search" />
      </div>
    </div>
  </div>
</template>

<script setup>
import { onMounted, reactive, ref } from 'vue'
import { useRouter } from 'vue-router'
import { ElMessage } from 'element-plus'
import { Search, Download } from '@element-plus/icons-vue'
import { getDailyLogs, exportDailyReport } from '@/api'

const router = useRouter()
const loading = ref(false)
const list = ref([])
const total = ref(0)
const dateRange = ref([])
const query = reactive({ page: 1, size: 10, userId: '' })

function params() {
  return {
    userId: query.userId || undefined,
    startDate: dateRange.value?.[0] || undefined,
    endDate: dateRange.value?.[1] || undefined
  }
}

async function fetchList() {
  loading.value = true
  try {
    const data = await getDailyLogs({ ...params(), page: query.page, size: query.size })
    list.value = data.records || []
    total.value = data.total || 0
  } finally {
    loading.value = false
  }
}

function search() {
  query.page = 1
  fetchList()
}

function reset() {
  query.userId = ''
  dateRange.value = []
  search()
}

function goUser(id) {
  router.push(`/users/${id}`)
}

async function exportExcel() {
  const blob = await exportDailyReport(params())
  const url = window.URL.createObjectURL(new Blob([blob]))
  const a = document.createElement('a')
  a.href = url
  a.download = '用户每日学习报表.xlsx'
  a.click()
  window.URL.revokeObjectURL(url)
  ElMessage.success('报表已导出')
}

onMounted(fetchList)
</script>

<style scoped>
.filter-form {
  margin-bottom: 6px;
}

.pager {
  display: flex;
  justify-content: flex-end;
  margin-top: 16px;
}

/* 当日复习目标：与"实际完成复习"区分展示 */
.target-count {
  display: inline-block;
  min-width: 34px;
  padding: 1px 8px;
  border-radius: 10px;
  background: rgba(246, 183, 60, 0.14);
  color: #d18b00;
  font-weight: 600;
}

/* 【生词本模块】新增生词数：青绿色胶囊，与复习目标区分 */
.notebook-count {
  display: inline-block;
  min-width: 34px;
  padding: 1px 8px;
  border-radius: 10px;
  background: rgba(63, 182, 168, 0.14);
  color: #2b8d82;
  font-weight: 600;
}
</style>
