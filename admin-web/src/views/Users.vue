<template>
  <div class="page-container">
    <div class="section-card">
      <div class="section-header">
        <div>
          <h2 class="page-title">用户管理</h2>
          <p class="page-desc">查看全部注册用户，进入详情可查看每日记忆统计与学习趋势</p>
        </div>
        <div class="filters">
          <el-input v-model="query.keyword" placeholder="手机号 / 昵称" clearable style="width: 200px"
                    :prefix-icon="Search" @keyup.enter="search" @clear="search" />
          <el-select v-model="query.status" placeholder="账号状态" clearable style="width: 130px" @change="search">
            <el-option label="正常" :value="1" />
            <el-option label="已禁用" :value="0" />
          </el-select>
          <el-button type="primary" :icon="Search" @click="search">查询</el-button>
        </div>
      </div>

      <el-table v-loading="loading" :data="list" stripe size="default" empty-text="暂无用户">
        <el-table-column label="用户" min-width="190">
          <template #default="{ row }">
            <div class="user-cell">
              <div class="avatar-sm">{{ (row.nickname || row.phone || 'U')[0] }}</div>
              <div>
                <div class="u-name">{{ row.nickname || '未命名' }}</div>
                <div class="u-phone">{{ row.phone }}</div>
              </div>
            </div>
          </template>
        </el-table-column>
        <el-table-column prop="createTime" label="注册时间" width="180" />
        <el-table-column label="状态" width="100" align="center">
          <template #default="{ row }">
            <el-tag :type="row.status === 1 ? 'success' : 'danger'" size="small" effect="light">
              {{ row.status === 1 ? '正常' : '已禁用' }}
            </el-tag>
          </template>
        </el-table-column>
        <el-table-column label="操作" width="250" align="right">
          <template #default="{ row }">
            <el-button link type="primary" @click="goDetail(row)">学习详情</el-button>
            <el-button v-if="row.status === 1" link type="danger" @click="changeStatus(row, 0)">禁用</el-button>
            <el-button v-else link type="success" @click="changeStatus(row, 1)">启用</el-button>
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
import { ElMessage, ElMessageBox } from 'element-plus'
import { Search } from '@element-plus/icons-vue'
import { getUserList, updateUserStatus } from '@/api'

const router = useRouter()
const loading = ref(false)
const list = ref([])
const total = ref(0)
const query = reactive({ page: 1, size: 10, keyword: '', status: null })

async function fetchList() {
  loading.value = true
  try {
    const data = await getUserList({
      page: query.page,
      size: query.size,
      keyword: query.keyword || undefined,
      status: query.status ?? undefined
    })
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

function goDetail(row) {
  router.push(`/users/${row.id}`)
}

async function changeStatus(row, status) {
  const action = status === 1 ? '启用' : '禁用'
  await ElMessageBox.confirm(`确定${action}用户「${row.nickname || row.phone}」吗？`, '提示', { type: 'warning' })
  await updateUserStatus(row.id, status)
  row.status = status
  ElMessage.success(`${action}成功`)
}

onMounted(fetchList)
</script>

<style scoped>
.filters {
  display: flex;
  gap: 10px;
  flex-wrap: wrap;
}

.user-cell {
  display: flex;
  align-items: center;
  gap: 10px;
}

.avatar-sm {
  width: 34px;
  height: 34px;
  border-radius: 10px;
  background: linear-gradient(135deg, #eef3ff, #dbe6ff);
  color: #4c7cf3;
  font-weight: 600;
  display: flex;
  align-items: center;
  justify-content: center;
}

.u-name {
  font-size: 14px;
  font-weight: 500;
}

.u-phone {
  font-size: 12px;
  color: #8b93a7;
  margin-top: 2px;
}

.pager {
  display: flex;
  justify-content: flex-end;
  margin-top: 16px;
}
</style>
