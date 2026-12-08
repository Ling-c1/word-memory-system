<template>
  <div class="page-container">
    <div class="section-card">
      <div class="section-header">
        <div>
          <h2 class="page-title">版本发布</h2>
          <p class="page-desc">
            发布后客户端下次启动会拿自己的 versionCode 与这里的最新版本比较：有更新就弹窗 → 下载 → 拉起系统安装器
          </p>
        </div>
        <div class="filters">
          <el-button :icon="Refresh" plain @click="fetchList">刷新</el-button>
          <el-button type="primary" :icon="Upload" @click="openForm()">发布新版本</el-button>
        </div>
      </div>

      <el-alert type="info" :closable="false" show-icon class="tip">
        <template #title>
          APK 先放到服务器 <code>/var/www/word-memory-dist/</code>，下载地址填
          <code>http://47.97.245.193/download/文件名.apk</code>；versionCode 必须比上一版大，签名必须与旧包一致，否则系统会拒绝覆盖安装。
        </template>
      </el-alert>

      <el-table v-loading="loading" :data="list" stripe size="default" empty-text="还没有发布过版本">
        <el-table-column prop="versionName" label="版本名" width="120">
          <template #default="{ row }">
            <span class="ver">v{{ row.versionName }}</span>
          </template>
        </el-table-column>
        <el-table-column prop="versionCode" label="versionCode" width="120" align="center" />
        <el-table-column label="安装包" min-width="260">
          <template #default="{ row }">
            <a class="link" :href="row.downloadUrl" target="_blank" rel="noreferrer">
              {{ row.downloadUrl }}
            </a>
            <div class="size">{{ formatSize(row.fileSize) }}</div>
          </template>
        </el-table-column>
        <el-table-column label="更新日志" min-width="220" show-overflow-tooltip>
          <template #default="{ row }">
            <span class="changelog">{{ (row.changelog || '').replace(/\n/g, '；') }}</span>
          </template>
        </el-table-column>
        <el-table-column label="强制更新" width="100" align="center">
          <template #default="{ row }">
            <el-tag v-if="row.forceUpdate === 1" type="danger" size="small" effect="plain">强制</el-tag>
            <span v-else class="text-muted">可跳过</span>
          </template>
        </el-table-column>
        <el-table-column prop="minSupportedCode" label="最低可用" width="100" align="center">
          <template #default="{ row }">
            <span class="text-muted">{{ row.minSupportedCode || 0 }}</span>
          </template>
        </el-table-column>
        <el-table-column label="状态" width="90" align="center">
          <template #default="{ row }">
            <el-tag :type="row.published === 1 ? 'success' : 'info'" size="small" effect="plain">
              {{ row.published === 1 ? '已发布' : '草稿' }}
            </el-tag>
          </template>
        </el-table-column>
        <el-table-column prop="updateTime" label="更新时间" width="170" />
        <el-table-column label="操作" width="130" align="right">
          <template #default="{ row }">
            <el-button link type="primary" @click="openForm(row)">编辑</el-button>
            <el-button link type="danger" @click="remove(row)">删除</el-button>
          </template>
        </el-table-column>
      </el-table>
    </div>

    <el-dialog v-model="dialog" :title="form.id ? '编辑版本' : '发布新版本'" width="560px">
      <el-form :model="form" label-width="110px">
        <el-form-item label="versionCode" required>
          <el-input-number v-model="form.versionCode" :min="1" :step="1" style="width: 180px" />
          <span class="hint">必须大于历史版本，客户端靠它判断新旧</span>
        </el-form-item>
        <el-form-item label="版本名" required>
          <el-input v-model="form.versionName" placeholder="如 1.3.0" style="width: 180px" />
        </el-form-item>
        <el-form-item label="下载地址" required>
          <el-input v-model="form.downloadUrl"
                    placeholder="http://47.97.245.193/download/word-memory-v1.3.0.apk" />
        </el-form-item>
        <el-form-item label="安装包大小">
          <el-input-number v-model="form.fileSize" :min="0" :step="1024" style="width: 200px" />
          <span class="hint">字节；客户端下载完用它校验完整性</span>
        </el-form-item>
        <el-form-item label="更新日志">
          <el-input v-model="form.changelog" type="textarea" :rows="4"
                    placeholder="每行一条，客户端按行显示" />
        </el-form-item>
        <el-form-item label="强制更新">
          <el-switch v-model="form.force" />
          <span class="hint">开启后弹窗不可关闭，必须更新才能继续用</span>
        </el-form-item>
        <el-form-item label="最低可用版本">
          <el-input-number v-model="form.minSupportedCode" :min="0" :step="1" style="width: 180px" />
          <span class="hint">低于该 versionCode 一律强制更新</span>
        </el-form-item>
        <el-form-item label="立即发布">
          <el-switch v-model="form.publish" />
          <span class="hint">关闭则保存为草稿，客户端看不到</span>
        </el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="dialog = false">取消</el-button>
        <el-button type="primary" :loading="saving" @click="submit">保存</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script setup>
import { onMounted, reactive, ref } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { Refresh, Upload } from '@element-plus/icons-vue'
import { getAppVersions, saveAppVersion, deleteAppVersion } from '@/api'

const list = ref([])
const loading = ref(false)
const saving = ref(false)
const dialog = ref(false)

const emptyForm = () => ({
  id: null,
  platform: 'android',
  versionCode: undefined,
  versionName: '',
  downloadUrl: '',
  fileSize: 0,
  changelog: '',
  force: false,
  minSupportedCode: 0,
  publish: true
})

const form = reactive(emptyForm())

const formatSize = (bytes) => {
  if (!bytes) return '未填写大小'
  const mb = bytes / 1024 / 1024
  return mb >= 1 ? `${mb.toFixed(1)} MB` : `${(bytes / 1024).toFixed(0)} KB`
}

const fetchList = async () => {
  loading.value = true
  try {
    list.value = await getAppVersions()
  } catch (e) {
    ElMessage.error(e.message || '加载失败')
  } finally {
    loading.value = false
  }
}

const openForm = (row) => {
  Object.assign(form, emptyForm())
  if (row) {
    Object.assign(form, {
      id: row.id,
      platform: row.platform,
      versionCode: row.versionCode,
      versionName: row.versionName,
      downloadUrl: row.downloadUrl,
      fileSize: row.fileSize,
      changelog: row.changelog || '',
      force: row.forceUpdate === 1,
      minSupportedCode: row.minSupportedCode || 0,
      publish: row.published === 1
    })
  }
  dialog.value = true
}

const submit = async () => {
  if (!form.versionCode || !form.versionName || !form.downloadUrl) {
    ElMessage.warning('versionCode / 版本名 / 下载地址都要填')
    return
  }
  saving.value = true
  try {
    await saveAppVersion({
      platform: form.platform || 'android',
      versionCode: form.versionCode,
      versionName: form.versionName,
      downloadUrl: form.downloadUrl,
      fileSize: form.fileSize || 0,
      changelog: form.changelog,
      forceUpdate: form.force ? 1 : 0,
      minSupportedCode: form.minSupportedCode || 0,
      published: form.publish ? 1 : 0
    })
    ElMessage.success('已保存，客户端下次启动即可检测到')
    dialog.value = false
    fetchList()
  } catch (e) {
    ElMessage.error(e.message || '保存失败')
  } finally {
    saving.value = false
  }
}

const remove = async (row) => {
  await ElMessageBox.confirm(
    `确定删除 v${row.versionName}（${row.versionCode}）吗？删除后客户端将不再收到该版本提示。`,
    '删除版本',
    { type: 'warning' }
  )
  try {
    await deleteAppVersion(row.id)
    ElMessage.success('已删除')
    fetchList()
  } catch (e) {
    ElMessage.error(e.message || '删除失败')
  }
}

onMounted(fetchList)
</script>

<style scoped>
.filters {
  display: flex;
  gap: 10px;
  flex-wrap: wrap;
}

.tip {
  margin-bottom: 14px;
}

.tip code {
  padding: 1px 5px;
  border-radius: 4px;
  background: rgba(64, 158, 255, 0.12);
  font-size: 12px;
}

.ver {
  font-weight: 600;
}

.link {
  color: #409eff;
  text-decoration: none;
  font-size: 12.5px;
  word-break: break-all;
}

.size {
  color: #909399;
  font-size: 12px;
  margin-top: 2px;
}

.changelog {
  color: #606266;
  font-size: 12.5px;
}

.text-muted {
  color: #a8abb2;
  font-size: 12.5px;
}

.hint {
  margin-left: 10px;
  color: #a8abb2;
  font-size: 12px;
}
</style>
