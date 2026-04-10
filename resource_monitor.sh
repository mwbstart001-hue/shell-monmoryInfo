#!/bin/bash

# 服务器资源监控信息采集脚本
# 功能：实时采集 CPU 使用率、总内存与可用内存信息，连续采集5次并计算波动范围与平均值

# 定义采集次数
COLLECT_COUNT=5
# 定义采集间隔（秒）
INTERVAL=2

# 初始化数组存储采集数据
declare -a cpu_data
declare -a mem_total_data
declare -a mem_avail_data
declare -a mem_used_percent_data

# 获取当前时间戳
start_time=$(date '+%Y-%m-%d %H:%M:%S')

echo "========================================"
echo "    服务器资源监控信息采集"
echo "========================================"
echo "采集开始时间: $start_time"
echo "采集次数: $COLLECT_COUNT 次"
echo "采集间隔: $INTERVAL 秒"
echo "========================================"
echo ""

# 采集数据函数
collect_data() {
    local i=$1
    
    # 获取 CPU 使用率（使用 top 命令获取整体 CPU 使用率）
    # 100% - 空闲 CPU = 实际使用率
    local cpu_idle=$(top -l 1 -n 0 | grep "CPU usage" | awk '{print $7}' | sed 's/%//' | tr -d '\n')
    local cpu_usage=$(echo "scale=2; 100 - $cpu_idle" | bc)
    
    # 获取内存信息（使用 vm_stat 和 sysctl）
    local page_size=$(vm_stat | grep "page size" | awk '{print $8}' | tr -d '.' | tr -d '\n')
    if [ -z "$page_size" ]; then
        page_size=4096  # 默认页面大小
    fi
    
    # 获取内存统计信息
    local vm_stats=$(vm_stat)
    local pages_free=$(echo "$vm_stats" | grep "Pages free" | awk '{print $3}' | tr -d '.' | tr -d '\n')
    local pages_active=$(echo "$vm_stats" | grep "Pages active" | awk '{print $3}' | tr -d '.' | tr -d '\n')
    local pages_inactive=$(echo "$vm_stats" | grep "Pages inactive" | awk '{print $3}' | tr -d '.' | tr -d '\n')
    local pages_wired=$(echo "$vm_stats" | grep "Pages wired down" | awk '{print $4}' | tr -d '.' | tr -d '\n')
    local pages_speculative=$(echo "$vm_stats" | grep "Pages speculative" | awk '{print $3}' | tr -d '.' | tr -d '\n')
    
    # 处理空值
    pages_free=${pages_free:-0}
    pages_active=${pages_active:-0}
    pages_inactive=${pages_inactive:-0}
    pages_wired=${pages_wired:-0}
    pages_speculative=${pages_speculative:-0}
    
    # 获取总物理内存
    local mem_total_bytes=$(sysctl -n hw.memsize | tr -d '\n')
    local mem_total_mb=$((mem_total_bytes / 1024 / 1024))
    
    # 计算已使用内存（active + wired）
    local pages_used=$((pages_active + pages_wired))
    local mem_used_mb=$((pages_used * page_size / 1024 / 1024))
    
    # 计算可用内存（free + inactive + speculative）
    local pages_available=$((pages_free + pages_inactive + pages_speculative))
    local mem_avail_mb=$((pages_available * page_size / 1024 / 1024))
    
    # 计算内存使用率
    local mem_used_percent=$(echo "scale=2; $mem_used_mb * 100 / $mem_total_mb" | bc)
    
    # 存储数据
    cpu_data[$i]=$cpu_usage
    mem_total_data[$i]=$mem_total_mb
    mem_avail_data[$i]=$mem_avail_mb
    mem_used_percent_data[$i]=$mem_used_percent
    
    # 输出当前采集数据
    local current_time=$(date '+%H:%M:%S')
    printf "[%s] 第 %d 次采集:\n" "$current_time" $((i + 1))
    printf "  CPU 使用率: %s%%\n" "$cpu_usage"
    printf "  总内存: %d MB (%.2f GB)\n" "$mem_total_mb" "$(echo "scale=2; $mem_total_mb / 1024" | bc)"
    printf "  可用内存: %d MB (%.2f GB)\n" "$mem_avail_mb" "$(echo "scale=2; $mem_avail_mb / 1024" | bc)"
    printf "  内存使用率: %s%%\n" "$mem_used_percent"
    echo ""
}

# 执行数据采集
echo "开始数据采集..."
echo ""

for ((i = 0; i < COLLECT_COUNT; i++)); do
    collect_data $i
    
    # 如果不是最后一次采集，则等待
    if [ $i -lt $((COLLECT_COUNT - 1)) ]; then
        sleep $INTERVAL
    fi
done

# 计算 CPU 统计值
calculate_cpu_stats() {
    local count=${#cpu_data[@]}
    
    if [ $count -eq 0 ]; then
        echo "0 0 0 0"
        return
    fi
    
    local sum=0
    local min=${cpu_data[0]}
    local max=${cpu_data[0]}
    
    for val in "${cpu_data[@]}"; do
        sum=$(echo "$sum + $val" | bc -l)
        
        if [ $(echo "$val < $min" | bc -l) -eq 1 ]; then
            min=$val
        fi
        
        if [ $(echo "$val > $max" | bc -l) -eq 1 ]; then
            max=$val
        fi
    done
    
    local avg=$(echo "scale=2; $sum / $count" | bc)
    local range=$(echo "scale=2; $max - $min" | bc)
    
    echo "$avg $min $max $range"
}

# 计算可用内存统计值
calculate_mem_avail_stats() {
    local count=${#mem_avail_data[@]}
    
    if [ $count -eq 0 ]; then
        echo "0 0 0 0"
        return
    fi
    
    local sum=0
    local min=${mem_avail_data[0]}
    local max=${mem_avail_data[0]}
    
    for val in "${mem_avail_data[@]}"; do
        sum=$(echo "$sum + $val" | bc -l)
        
        if [ $(echo "$val < $min" | bc -l) -eq 1 ]; then
            min=$val
        fi
        
        if [ $(echo "$val > $max" | bc -l) -eq 1 ]; then
            max=$val
        fi
    done
    
    local avg=$(echo "scale=2; $sum / $count" | bc)
    local range=$(echo "scale=2; $max - $min" | bc)
    
    echo "$avg $min $max $range"
}

# 计算内存使用率统计值
calculate_mem_percent_stats() {
    local count=${#mem_used_percent_data[@]}
    
    if [ $count -eq 0 ]; then
        echo "0 0 0 0"
        return
    fi
    
    local sum=0
    local min=${mem_used_percent_data[0]}
    local max=${mem_used_percent_data[0]}
    
    for val in "${mem_used_percent_data[@]}"; do
        sum=$(echo "$sum + $val" | bc -l)
        
        if [ $(echo "$val < $min" | bc -l) -eq 1 ]; then
            min=$val
        fi
        
        if [ $(echo "$val > $max" | bc -l) -eq 1 ]; then
            max=$val
        fi
    done
    
    local avg=$(echo "scale=2; $sum / $count" | bc)
    local range=$(echo "scale=2; $max - $min" | bc)
    
    echo "$avg $min $max $range"
}

# 计算统计数据
cpu_stats=$(calculate_cpu_stats)
mem_avail_stats=$(calculate_mem_avail_stats)
mem_used_percent_stats=$(calculate_mem_percent_stats)

# 解析统计数据
read cpu_avg cpu_min cpu_max cpu_range <<< "$cpu_stats"
read mem_avail_avg mem_avail_min mem_avail_max mem_avail_range <<< "$mem_avail_stats"
read mem_used_avg mem_used_min mem_used_max mem_used_range <<< "$mem_used_percent_stats"

# 获取结束时间
end_time=$(date '+%Y-%m-%d %H:%M:%S')

# 输出统计结果
echo "========================================"
echo "         监控数据统计报告"
echo "========================================"
echo "采集结束时间: $end_time"
echo "采集次数: $COLLECT_COUNT 次"
echo "========================================"
echo ""

echo "【CPU 使用率统计】"
echo "----------------------------------------"
printf "  平均值: %s%%\n" "$cpu_avg"
printf "  最小值: %s%%\n" "$cpu_min"
printf "  最大值: %s%%\n" "$cpu_max"
printf "  波动范围: %s%%\n" "$cpu_range"
echo ""

echo "【内存使用情况统计】"
echo "----------------------------------------"
printf "  总内存: %d MB (%.2f GB)\n" "${mem_total_data[0]}" "$(echo "scale=2; ${mem_total_data[0]} / 1024" | bc)"
echo ""
echo "  可用内存统计:"
printf "    平均值: %s MB (%.2f GB)\n" "$mem_avail_avg" "$(echo "scale=2; $mem_avail_avg / 1024" | bc)"
printf "    最小值: %s MB (%.2f GB)\n" "$mem_avail_min" "$(echo "scale=2; $mem_avail_min / 1024" | bc)"
printf "    最大值: %s MB (%.2f GB)\n" "$mem_avail_max" "$(echo "scale=2; $mem_avail_max / 1024" | bc)"
printf "    波动范围: %s MB (%.2f GB)\n" "$mem_avail_range" "$(echo "scale=2; $mem_avail_range / 1024" | bc)"
echo ""
echo "  内存使用率统计:"
printf "    平均值: %s%%\n" "$mem_used_avg"
printf "    最小值: %s%%\n" "$mem_used_min"
printf "    最大值: %s%%\n" "$mem_used_max"
printf "    波动范围: %s%%\n" "$mem_used_range"
echo ""

echo "【原始数据汇总】"
echo "----------------------------------------"
echo "  序号    CPU使用率    可用内存(MB)    内存使用率"
echo "  ----    ---------    ------------    ----------"
for ((i = 0; i < COLLECT_COUNT; i++)); do
    printf "  %2d      %6s%%      %8s        %6s%%\n" \
        $((i + 1)) \
        "${cpu_data[$i]}" \
        "${mem_avail_data[$i]}" \
        "${mem_used_percent_data[$i]}"
done
echo ""
echo "========================================"
echo "              采集完成"
echo "========================================"
