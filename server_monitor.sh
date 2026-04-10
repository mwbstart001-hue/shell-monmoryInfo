#!/bin/bash

server_monitor() {
    local collect_count=5
    local interval=1
    local cpu_data=()
    local mem_used_data=()
    local mem_total=0
    local mem_available_data=()

    echo "=========================================="
    echo "      服务器资源监控信息采集脚本"
    echo "=========================================="
    echo ""
    echo "开始采集数据（共 ${collect_count} 次）..."
    echo "------------------------------------------"

    for ((i=1; i<=collect_count; i++)); do
        local cpu_usage
        cpu_usage=$(ps -A -o %cpu | awk '{sum+=$1} END {printf "%.1f", sum}')

        local mem_info
        mem_info=$(vm_stat | head -10)
        local page_size=4096

        local pages_free
        pages_free=$(echo "$mem_info" | grep "Pages free" | awk '{print $3}' | tr -d '.')
        local pages_active
        pages_active=$(echo "$mem_info" | grep "Pages active" | awk '{print $3}' | tr -d '.')
        local pages_inactive
        pages_inactive=$(echo "$mem_info" | grep "Pages inactive" | awk '{print $3}' | tr -d '.')
        local pages_speculative
        pages_speculative=$(echo "$mem_info" | grep "Pages speculative" | awk '{print $3}' | tr -d '.')
        local pages_wired
        pages_wired=$(echo "$mem_info" | grep "Pages wired down" | awk '{print $4}' | tr -d '.')

        pages_free=${pages_free:-0}
        pages_active=${pages_active:-0}
        pages_inactive=${pages_inactive:-0}
        pages_speculative=${pages_speculative:-0}
        pages_wired=${pages_wired:-0}

        local total_pages=$((pages_free + pages_active + pages_inactive + pages_speculative + pages_wired))
        mem_total=$((total_pages * page_size / 1024 / 1024))

        local used_pages=$((pages_active + pages_wired))
        local mem_used=$((used_pages * page_size / 1024 / 1024))
        local mem_available=$((pages_free + pages_inactive + pages_speculative))
        mem_available=$((mem_available * page_size / 1024 / 1024))

        cpu_data+=("$cpu_usage")
        mem_used_data+=("$mem_used")
        mem_available_data+=("$mem_available")

        echo "第 ${i} 次采集：CPU: ${cpu_usage}% | 已用内存: ${mem_used}MB | 可用内存: ${mem_available}MB"

        if [ $i -lt $collect_count ]; then
            sleep $interval
        fi
    done

    echo ""
    echo "=========================================="
    echo "           监控结果汇总"
    echo "=========================================="
    echo ""

    local cpu_sum=0
    local cpu_min=${cpu_data[0]}
    local cpu_max=${cpu_data[0]}

    for cpu in "${cpu_data[@]}"; do
        cpu_sum=$(echo "$cpu_sum + $cpu" | bc)
        if (( $(echo "$cpu < $cpu_min" | bc -l) )); then
            cpu_min=$cpu
        fi
        if (( $(echo "$cpu > $cpu_max" | bc -l) )); then
            cpu_max=$cpu
        fi
    done

    local cpu_avg=$(echo "scale=1; $cpu_sum / $collect_count" | bc)
    local cpu_range=$(echo "$cpu_max - $cpu_min" | bc)

    echo "【CPU 使用率统计】"
    echo "  平均值: ${cpu_avg}%"
    echo "  最小值: ${cpu_min}%"
    echo "  最大值: ${cpu_max}%"
    echo "  波动范围: ${cpu_range}%"
    echo ""

    local mem_used_sum=0
    local mem_used_min=${mem_used_data[0]}
    local mem_used_max=${mem_used_data[0]}

    for mem in "${mem_used_data[@]}"; do
        mem_used_sum=$((mem_used_sum + mem))
        if [ $mem -lt $mem_used_min ]; then
            mem_used_min=$mem
        fi
        if [ $mem -gt $mem_used_max ]; then
            mem_used_max=$mem
        fi
    done

    local mem_used_avg=$((mem_used_sum / collect_count))
    local mem_used_range=$((mem_used_max - mem_used_min))

    echo "【内存使用统计】"
    echo "  总内存: ${mem_total}MB"
    echo "  已用内存平均值: ${mem_used_avg}MB"
    echo "  已用内存最小值: ${mem_used_min}MB"
    echo "  已用内存最大值: ${mem_used_max}MB"
    echo "  已用内存波动范围: ${mem_used_range}MB"
    echo ""

    local mem_avail_sum=0
    local mem_avail_min=${mem_available_data[0]}
    local mem_avail_max=${mem_available_data[0]}

    for mem in "${mem_available_data[@]}"; do
        mem_avail_sum=$((mem_avail_sum + mem))
        if [ $mem -lt $mem_avail_min ]; then
            mem_avail_min=$mem
        fi
        if [ $mem -gt $mem_avail_max ]; then
            mem_avail_max=$mem
        fi
    done

    local mem_avail_avg=$((mem_avail_sum / collect_count))
    local mem_avail_range=$((mem_avail_max - mem_avail_min))

    echo "【可用内存统计】"
    echo "  可用内存平均值: ${mem_avail_avg}MB"
    echo "  可用内存最小值: ${mem_avail_min}MB"
    echo "  可用内存最大值: ${mem_avail_max}MB"
    echo "  可用内存波动范围: ${mem_avail_range}MB"
    echo ""

    echo "=========================================="
    echo "           详细采集数据"
    echo "=========================================="
    echo ""
    echo "采集次数 | CPU使用率 | 已用内存(MB) | 可用内存(MB)"
    echo "---------|-----------|--------------|-------------"
    for ((i=0; i<collect_count; i++)); do
        printf "   %d     |   %5s%%   |     %4d      |     %4d\n" $((i+1)) "${cpu_data[i]}" "${mem_used_data[i]}" "${mem_available_data[i]}"
    done

    echo ""
    echo "=========================================="
    echo "         监控采集完成"
    echo "=========================================="
}

server_monitor
