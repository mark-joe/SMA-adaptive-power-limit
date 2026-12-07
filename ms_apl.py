#!/usr/bin/env python

import time
from datetime import datetime
import sys

def update_needs(state):
	boiler_in_need(state)
	battery_in_need(state)

def boiler_in_need(state):

	USAGE = state.boiler_heating * 1150
	if state.boiler_temperature < 74: 
		state.boiler_in_need = True
		state.boiler_using = USAGE
		return
	if state.boiler_heating: 
		state.boiler_in_need = True
		state.boiler_using = USAGE
		return
	state.boiler_in_need = False
	state.boiler_using = 0

def battery_in_need(state):

	current = state.BMS_current
	if -0.25 < current < 0: current = 0  # current can become -0.2 in offline mode ...
	USAGE = current * state.BMS_voltage # only used for usage, better on the low side
	if USAGE < 0: USAGE = 0

	if state.BMS_SOC < 100: 
		state.battery_in_need = True
		state.battery_using = USAGE
		return
	if USAGE > 0: 
		state.battery_in_need = True
		state.battery_using = USAGE
		return 
	state.battery_in_need = False
	state.battery_using = USAGE

def format_ts(ts):
	dt = datetime.fromtimestamp(ts)
	return(dt.strftime("%Y-%m-%d %H:%M:%S"))

def check_times(now, state):
	now_string = format_ts(now)

	with state.lock:
		print("SMA", now_string, format_ts(state.SMA_timestamp), now - state.SMA_timestamp )
		print("boiler", now_string, format_ts(state.boiler_timestamp), now - state.boiler_timestamp )
		print("BMS", now_string, format_ts(state.BMS_timestamp), now - state.BMS_timestamp )
		print("P1", now_string, format_ts(state.P1_timestamp), now - state.P1_timestamp )
		sys.stdout.flush()

		if now - state.boiler_timestamp > 20:
			print("ERROR: boiler timestamp too old", now_string, format_ts(state.boiler_timestamp), now - state.boiler_timestamp )
			return False
		if now - state.BMS_timestamp > 10:
			print("ERROR: BMS timestamp too old", now_string, format_ts(state.BMS_timestamp), now - state.BMS_timestamp )
			return False
		if now - state.P1_timestamp > 10:
			print("ERROR: P1 timestamp too old", now_string, format_ts(state.P1_timestamp), now - state.P1_timestamp )
			return False
		if now - state.SMA_timestamp > 10:
			print("ERROR: SMA timestamp too old", now_string, format_ts(state.SMA_timestamp), now - state.SMA_timestamp )
			return False
		return True

