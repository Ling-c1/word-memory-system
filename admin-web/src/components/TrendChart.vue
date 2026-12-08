<template>
  <div ref="chartRef" class="trend-chart" :style="{ height: height + 'px' }"></div>
</template>

<script setup>
import { onBeforeUnmount, onMounted, ref, watch, nextTick } from 'vue'
import * as echarts from 'echarts'

/**
 * 学习趋势图表组件（ECharts）
 * X 轴：日期
 * Y 轴：每日复习次数（折线 + 渐变面积）、每日新词数量（柱状）、每日复习单词数（虚线，默认隐藏可点图例开启）
 */
const props = defineProps({
  dates: { type: Array, default: () => [] },
  newWordCounts: { type: Array, default: () => [] },
  reviewWordCounts: { type: Array, default: () => [] },
  reviewTimes: { type: Array, default: () => [] },
  height: { type: Number, default: 340 }
})

const chartRef = ref(null)
let chart = null
let observer = null

function buildOption() {
  const isLongRange = props.dates.length > 14
  return {
    color: ['#4c7cf3', '#f6b73c', '#3fb6a8'],
    grid: { left: 8, right: 42, top: 50, bottom: 4, containLabel: true },
    tooltip: {
      trigger: 'axis',
      confine: true,
      axisPointer: { type: 'shadow', shadowStyle: { color: 'rgba(76,124,243,0.06)' } },
      backgroundColor: 'rgba(28,35,51,0.92)',
      borderWidth: 0,
      padding: [10, 14],
      textStyle: { color: '#fff', fontSize: 12 },
      formatter(params) {
        if (!params.length) return ''
        const title = params[0].axisValue
        const rows = params
          .map(
            (p) =>
              `<div style="display:flex;justify-content:space-between;gap:18px;line-height:20px">
                 <span>${p.marker}${p.seriesName}</span>
                 <b>${p.value ?? 0}</b>
               </div>`
          )
          .join('')
        return `<div style="font-weight:600;margin-bottom:6px">${title}</div>${rows}`
      }
    },
    legend: {
      top: 4,
      right: 0,
      itemWidth: 10,
      itemHeight: 10,
      itemGap: 18,
      icon: 'roundRect',
      textStyle: { color: '#6b7488', fontSize: 12 }
    },
    xAxis: {
      type: 'category',
      data: props.dates,
      boundaryGap: true,
      axisLine: { lineStyle: { color: '#e6e9f2' } },
      axisTick: { show: false },
      axisLabel: {
        color: '#8b93a7',
        fontSize: 11,
        margin: 12,
        // 30 天时每 5 天显示一个刻度，避免拥挤
        interval: isLongRange ? 4 : 0,
        formatter: (v) => (v ? v.slice(5) : '')
      }
    },
    yAxis: {
      type: 'value',
      // 单位在提示框与图例中已表达，这里不再放轴标题，避免与刻度重叠
      splitLine: { lineStyle: { color: '#f1f3f8' } },
      axisLabel: { color: '#8b93a7', fontSize: 11 },
      minInterval: 1
    },
    series: [
      {
        name: '新词数量',
        type: 'bar',
        barMaxWidth: isLongRange ? 12 : 22,
        data: props.newWordCounts,
        itemStyle: {
          borderRadius: [4, 4, 0, 0],
          color: new echarts.graphic.LinearGradient(0, 0, 0, 1, [
            { offset: 0, color: '#ffd27a' },
            { offset: 1, color: '#f6b73c' }
          ])
        }
      },
      {
        name: '复习次数',
        type: 'line',
        smooth: true,
        symbol: 'circle',
        symbolSize: 6,
        showSymbol: !isLongRange,
        z: 5,
        data: props.reviewTimes,
        lineStyle: { width: 2.6, color: '#4c7cf3' },
        itemStyle: { color: '#4c7cf3', borderColor: '#fff', borderWidth: 2 },
        areaStyle: {
          color: new echarts.graphic.LinearGradient(0, 0, 0, 1, [
            { offset: 0, color: 'rgba(76,124,243,0.26)' },
            { offset: 1, color: 'rgba(76,124,243,0.01)' }
          ])
        }
      },
      {
        name: '复习单词数',
        type: 'line',
        smooth: true,
        symbol: 'circle',
        symbolSize: 5,
        showSymbol: false,
        data: props.reviewWordCounts,
        lineStyle: { width: 1.8, type: 'dashed', color: '#3fb6a8' },
        itemStyle: { color: '#3fb6a8' }
      }
    ]
  }
}

function render() {
  if (!chart) return
  chart.setOption(buildOption(), { notMerge: true })
}

onMounted(async () => {
  await nextTick()
  chart = echarts.init(chartRef.value)
  render()
  // 自适应容器宽度变化（侧边栏折叠、窗口缩放）
  observer = new ResizeObserver(() => chart && chart.resize())
  observer.observe(chartRef.value)
})

watch(
  () => [props.dates, props.newWordCounts, props.reviewWordCounts, props.reviewTimes],
  () => render(),
  { deep: true }
)

onBeforeUnmount(() => {
  observer && observer.disconnect()
  chart && chart.dispose()
  chart = null
})
</script>

<style scoped>
.trend-chart {
  width: 100%;
}
</style>
