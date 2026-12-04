#!/usr/bin/env bash
# One line of JSON describing this machine's GPU, for Home Assistant's
# command_line sensor (sensor.stephs_pc_gpu), which calls it over ssh:
#
#   ssh steph@stephs-pc gpu-stats
#   {"utilization":4,"memory_used":1163,"memory_total":24564,"temperature":41,"power":34.17,"fan":30}
#
# Fields nvidia-smi reports as [N/A] (fan speed on some cards, power draw on
# others) become JSON null rather than breaking the whole object. Only the first
# GPU is reported. nvidia-smi and awk come from the login PATH, which pam_env
# gives even to a non-interactive `ssh host command`.
set -euo pipefail

nvidia-smi \
	--query-gpu=utilization.gpu,memory.used,memory.total,temperature.gpu,power.draw,fan.speed \
	--format=csv,noheader,nounits |
	awk -F', *' '
		NR == 1 {
			for (i = 1; i <= NF; i++)
				if ($i !~ /^[0-9]+(\.[0-9]+)?$/) $i = "null"
			printf "{\"utilization\":%s,\"memory_used\":%s,\"memory_total\":%s,\"temperature\":%s,\"power\":%s,\"fan\":%s}\n",
				$1, $2, $3, $4, $5, $6
		}'
