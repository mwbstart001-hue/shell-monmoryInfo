#!/bin/bash

echo "================================================"
echo "      服务器资源监控信息采集脚本"
echo "================================================"
echo ""

SAMPLE_COUNT=5
INTERVAL=1

cpu_values=()
mem_total_values=()
mem_free_values=()
mem_used_percent_values=()

echo "开始采集监控数据，共采集 ${SAMPLE_COUNT} 次，间隔 ${INTERVAL} 秒..."
echo ""

for ((i=1; i<=SAMPLE_COUNT; i++)); do
    cpu_idle=$(top -bn1 | grep "Cpu(s)" | awk '{print $8}' | cut -d'%' -f1)
    if [ -z "$cpu_idle" ]; then
        cpu_idle=$(top -bn1 | grep "%Cpu(s)" | awk '{print $8}' | cut -d',' -f1)
    fi
    cpu_usage=$(echo "100 - $cpu_idle" | bc -l 2>/dev/null || echo "scale=2; 100 - $cpu_idle" | bc 2>/dev/null)
    
    mem_info=$(free -m 2>/dev/null)
    if [ -z "$mem_info" ]; then
        mem_total=$(vm_stat | grep "Pages free" | awk '{print $3}' | sed 's/\.//')
        mem_total=$((mem_total * 4 / 1024))
        mem_free=$mem_total
        mem_used_percent=0
    else
        mem_total=$(echo "$mem_info" | grep "Mem:" | awk '{print $2}')
        mem_free=$(echo "$mem_info" | grep "Mem:" | awk '{print $7}')
        mem_used=$((mem_total - mem_free))
        mem_used_percent=$(echo "scale=2; $mem_used * 100 / $mem_total" | bc)
    fi
    
    cpu_usage_formatted=$(printf "%.2f" $cpu_usage)
    cpu_values+=($cpu_usage_formatted)
    mem_total_values+=($mem_total)
    mem_free_values+=($mem_free)
    mem_used_percent_values+=($mem_used_percent)
    
    echo "[第 $i 次采集]"
    echo "  CPU 使用率: ${cpu_usage_formatted}%"
    echo "  总内存: ${mem_total} MB"
    echo "  可用内存: ${mem_free} MB"
    echo "  内存使用率: ${mem_used_percent}%"
    echo ""
    
    if [ $i -lt $SAMPLE_COUNT ]; then
        sleep $INTERVAL
    fi
done

echo "================================================"
echo "                统计分析结果"
echo "================================================"
echo ""

calculate_stats() {
    local name=$1
    local unit=$2
    shift 2
    local values=("$@")
    
    min=${values[0]}
    max=${values[0]}
    sum=0
    count=${#values[@]}
    
    for v in "${values[@]}"; do
        sum=$(echo "scale=4; $sum + $v" | bc)
        
        cmp_min=$(echo "$v < $min" | bc)
        if [ $cmp_min -eq 1 ]; then
            min=$v
        fi
        
        cmp_max=$(echo "$v > $max" | bc)
        if [ $cmp_max -eq 1 ]; then
            max=$v
        fi
    done
    
    avg=$(echo "scale=2; $sum / $count" | bc)
    range=$(echo "scale=2; $max - $min" | bc)
    
    echo "【${name}】"
    echo "  最小值: ${min}${unit}"
    echo "  最大值: ${max}${unit}"
    echo "  波动范围: ${range}${unit}"
    echo "  平均值: ${avg}${unit}"
    echo ""
}

calculate_stats "CPU 使用率" "%" "${cpu_values[@]}"
calculate_stats "内存使用率" "%" "${mem_used_percent_values[@]}"

echo "【内存信息】"
avg_mem_total=$(IFS="+"; echo "scale=2; ($(echo "${mem_total_values[*]}")) / ${#mem_total_values[@]}" | bc)
avg_mem_free=$(IFS="+"; echo "scale=2; ($(echo "${mem_free_values[*]}")) / ${#mem_free_values[@]}" | bc)
echo "  平均总内存: ${avg_mem_total} MB"
echo "  平均可用内存: ${avg_mem_free} MB"
echo ""

echo "================================================"
echo "              采集完成！"
echo "================================================"
