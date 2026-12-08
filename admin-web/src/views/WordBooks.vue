<template>
  <div class="page-container">
    <div class="section-card">
      <div class="section-header">
        <div>
          <h2 class="page-title">官方词库</h2>
          <p class="page-desc">管理员上传的公共词本，所有用户可在 App 中直接选用；用户自己导入的词本彼此不可见</p>
        </div>
        <div class="filters">
          <el-input v-model="keyword" placeholder="词本名称" clearable style="width: 180px"
                    :prefix-icon="Search" @keyup.enter="search" @clear="search" />
          <el-button :icon="Download" plain @click="downloadTemplate">下载 CSV 模板</el-button>
          <el-button type="primary" :icon="Upload" @click="openUpload">上传词本</el-button>
        </div>
      </div>

      <el-table v-loading="loading" :data="list" stripe size="default" empty-text="还没有官方词本">
        <el-table-column prop="name" label="词本名称" min-width="200" />
        <el-table-column label="标签" width="120" align="center">
          <template #default="{ row }">
            <el-tag v-if="row.tag" size="small" effect="plain">{{ row.tag }}</el-tag>
            <span v-else class="text-muted">-</span>
          </template>
        </el-table-column>
        <el-table-column prop="wordCount" label="单词数" width="100" align="center" />
        <el-table-column prop="description" label="简介" min-width="180" show-overflow-tooltip />
        <el-table-column prop="createTime" label="上传时间" width="180" />
        <el-table-column label="操作" width="100" align="right">
          <template #default="{ row }">
            <el-button link type="danger" @click="remove(row)">删除</el-button>
          </template>
        </el-table-column>
      </el-table>

      <div class="pager">
        <el-pagination background layout="total, prev, pager, next" :total="total"
                       v-model:current-page="query.page" :page-size="query.size" @current-change="fetchList" />
      </div>
    </div>

    <!-- 上传弹窗 -->
    <el-dialog v-model="dialogVisible" title="上传官方词本" width="520px" :close-on-click-modal="false">
      <el-form ref="formRef" :model="form" :rules="rules" label-width="88px">
        <el-form-item label="词本名称" prop="name">
          <el-input v-model="form.name" placeholder="如：考研核心词汇 5500" />
        </el-form-item>
        <el-form-item label="标签">
          <el-select v-model="form.tag" placeholder="选择标签" style="width: 100%">
            <el-option v-for="t in tags" :key="t" :label="t" :value="t" />
          </el-select>
        </el-form-item>
        <el-form-item label="简介">
          <el-input v-model="form.description" type="textarea" :rows="2" placeholder="选填" />
        </el-form-item>
        <el-form-item label="单词文件" prop="file">
          <el-upload drag :auto-upload="false" :limit="1" accept=".csv,.txt" :on-change="onFileChange"
                     :on-remove="() => (form.file = null)" :file-list="fileList">
            <el-icon class="el-icon--upload"><UploadFilled /></el-icon>
            <div class="el-upload__text">拖拽文件到此处，或 <em>点击选择</em></div>
            <template #tip>
              <div class="el-upload__tip">
                支持 .csv / .txt，字段顺序：单词,音标,中文释义,例句,例句翻译,图片url
              </div>
            </template>
          </el-upload>
        </el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="dialogVisible = false">取消</el-button>
        <el-button type="primary" :loading="submitting" @click="submit">开始上传</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script setup>
import { onMounted, reactive, ref } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { Search, Upload, Download, UploadFilled } from '@element-plus/icons-vue'
import { getOfficialBooks, uploadOfficialBook, deleteOfficialBook } from '@/api'

const loading = ref(false)
const list = ref([])
const total = ref(0)
const keyword = ref('')
const query = reactive({ page: 1, size: 10 })

const dialogVisible = ref(false)
const submitting = ref(false)
const formRef = ref()
const fileList = ref([])
const tags = ['高考', 'CET4', 'CET6', '考研', '雅思', '托福']
const form = reactive({ name: '', tag: '', description: '', file: null })
const rules = {
  name: [{ required: true, message: '请填写词本名称', trigger: 'blur' }],
  file: [{ required: true, message: '请选择单词文件', trigger: 'change' }]
}

async function fetchList() {
  loading.value = true
  try {
    const data = await getOfficialBooks({ page: query.page, size: query.size, keyword: keyword.value || undefined })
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

function openUpload() {
  form.name = ''
  form.tag = ''
  form.description = ''
  form.file = null
  fileList.value = []
  dialogVisible.value = true
}

function onFileChange(file) {
  form.file = file.raw
  fileList.value = [file]
}

async function submit() {
  await formRef.value.validate()
  const fd = new FormData()
  fd.append('file', form.file)
  fd.append('name', form.name)
  fd.append('tag', form.tag || '')
  fd.append('description', form.description || '')
  submitting.value = true
  try {
    const res = await uploadOfficialBook(fd)
    ElMessage.success(`上传成功，共导入 ${res.successCount} 个单词`)
    if (res.errors?.length) {
      ElMessage.warning(`有 ${res.errors.length} 行被跳过，查看控制台了解详情`)
      console.warn('导入跳过的行：', res.errors)
    }
    dialogVisible.value = false
    fetchList()
  } finally {
    submitting.value = false
  }
}

async function remove(row) {
  await ElMessageBox.confirm(`删除后用户将无法再选用「${row.name}」，确定删除吗？`, '提示', { type: 'warning' })
  await deleteOfficialBook(row.id)
  ElMessage.success('已删除')
  fetchList()
}

/** 生成一份示例 CSV 模板，方便运营按规范整理词表 */
function downloadTemplate() {
  const rows = [
    '单词,音标,中文释义,例句,例句翻译,图片url',
    'abandon,/əˈbændən/,v. 放弃；抛弃,He abandoned the plan.,他放弃了这个计划。,',
    'ability,/əˈbɪləti/,n. 能力；才能,She has the ability to lead.,她有领导能力。,'
  ]
  const blob = new Blob(['\uFEFF' + rows.join('\n')], { type: 'text/csv;charset=utf-8' })
  const url = window.URL.createObjectURL(blob)
  const a = document.createElement('a')
  a.href = url
  a.download = '官方词本导入模板.csv'
  a.click()
  window.URL.revokeObjectURL(url)
}

onMounted(fetchList)
</script>

<style scoped>
.filters {
  display: flex;
  gap: 10px;
  flex-wrap: wrap;
}

.pager {
  display: flex;
  justify-content: flex-end;
  margin-top: 16px;
}
</style>
