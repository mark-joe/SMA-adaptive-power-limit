#!/usr/bin/env python 

# start in the morning, before sunrise. There it waits until action
# Finishes after EVENING_SWITCH

import paho.mqtt.client as mqtt
import time
from datetime import datetime
import json
import argparse
import signal
import sys
import os
from apl_class import MqttState
import sma_apl
import ms_apl
# import threading

WATT_MARGIN = 518  # this is 0.1 * 3680+1500
WATT_MARGIN = 259  # this is 0.05 * 3680+1500

MQTT_INTERVAL = 10

def go_down(sig, frame):
	print('You pressed Ctrl+C!')
	print("sig:", sig)
	sma_apl.release(wait=False)
	state.clear()
	ret = state.mqtt_client.publish("APL/json",state.json())
	time.sleep(1)
	state.mqtt_client.disconnect()
	if os.path.isfile("/home/markjoe/apl/.lock"):
		os.unlink("/home/markjoe/apl/.lock")
	sys.exit(0)

def on_connect(client, userdata, flags, rc):
	print("MQTT connected with result code "+str(rc))
# Subscribing in on_connect() means that if we lose the connection and
# reconnect then subscriptions will be renewed.
	client.subscribe("p1monitor/smartmeter/consumption_kw")
	client.subscribe("p1monitor/smartmeter/production_kw")
	client.subscribe("JK-BMS/SOC")
	client.subscribe("JK-BMS/current")
	client.subscribe("JK-BMS/voltage")
	client.subscribe("boiler/last_temperature")
	client.subscribe("boiler/heating_on")
	client.subscribe("sun/updown")
	client.subscribe("SMA/SB36_grid_power_Watt")
	client.subscribe("SMA/SB15_grid_power_Watt")

def on_message(client, userdata, msg):
	# userdata is your MqttState instance
	receive_time = int(time.time())  # Unix epoch timestamp
	if VERBOSE: 
		print("MQTT",msg.topic+" "+str(receive_time)+" "+str(msg.payload))

	with userdata.lock:
		if msg.topic == "p1monitor/smartmeter/consumption_kw":
			userdata.P1_consumption = float(msg.payload.decode()) * 1000.0
			userdata.P1_timestamp = receive_time
		if msg.topic == "p1monitor/smartmeter/production_kw":
			userdata.P1_production = float(msg.payload.decode()) * 1000.0
			userdata.P1_timestamp = receive_time
		if msg.topic == "JK-BMS/SOC":
			userdata.BMS_SOC = float(msg.payload.decode())
			userdata.BMS_timestamp = receive_time
		if msg.topic == "JK-BMS/current":
			userdata.BMS_current = float(msg.payload.decode())
			userdata.BMS_timestamp = receive_time
		if msg.topic == "JK-BMS/voltage":
			userdata.BMS_voltage = float(msg.payload.decode())
			userdata.BMS_timestamp = receive_time
		if msg.topic == "boiler/last_temperature":
			userdata.boiler_temperature = float(msg.payload.decode())
			userdata.boiler_timestamp = receive_time
		if msg.topic == "boiler/heating_on":
			userdata.boiler_heating = bool(int(msg.payload.decode()))
			userdata.boiler_timestamp = receive_time
		if msg.topic == "sun/updown":
			userdata.sun = json.loads(msg.payload.decode())
		if msg.topic == "SMA/SB36_grid_power_Watt":
			userdata.SB36_generation = float(msg.payload.decode())
			userdata.SMA_timestamp = receive_time
		if msg.topic == "SMA/SB15_grid_power_Watt":
			userdata.SB15_generation = float(msg.payload.decode())
			userdata.SMA_timestamp = receive_time
		ms_apl.update_needs(userdata)
		userdata.dirty = True

# def format_ts(ts):
# 	dt = datetime.fromtimestamp(ts)
# 	return(dt.strftime("%Y-%m-%d %H:%M:%S"))
# 
# def check_times(now, state):
# 	now_string = format_ts(now)
# 
# # 	with state.lock:
# 		print("SMA", now_string, format_ts(state.SMA_timestamp), now - state.SMA_timestamp )
# 		print("boiler", now_string, format_ts(state.boiler_timestamp), now - state.boiler_timestamp )
# 		print("BMS", now_string, format_ts(state.BMS_timestamp), now - state.BMS_timestamp )
# 		print("P1", now_string, format_ts(state.P1_timestamp), now - state.P1_timestamp )
# 		sys.stdout.flush()
# 
#		if now - state.boiler_timestamp > 20: 
#			print("ERROR: boiler timestamp too old", now_string, format_ts(state.boiler_timestamp), now - state.boiler_timestamp )
#			return False
#		if now - state.BMS_timestamp > 10: 
#			print("ERROR: BMS timestamp too old", now_string, format_ts(state.BMS_timestamp), now - state.BMS_timestamp )
#			return False
#		if now - state.P1_timestamp > 10: 
#			print("ERROR: P1 timestamp too old", now_string, format_ts(state.P1_timestamp), now - state.P1_timestamp )
#			return False
#		if now - state.SMA_timestamp > 10: 
#			print("ERROR: SMA timestamp too old", now_string, format_ts(state.SMA_timestamp), now - state.SMA_timestamp )
#			return False
#		return True

parser = argparse.ArgumentParser()
parser.add_argument('--verbose', '-v', action='store_true')
parser.add_argument('--dry', action='store_true')
args = parser.parse_args()
VERBOSE = args.verbose

#parser.add_argument('--charge', action='store_true')
#parser.add_argument('--force', action='store_true')
#parser.add_argument('--discharge', action='store_true')
#parser.add_argument('--sun', action='store_true')
#parser.add_argument('--quiet','-q', action='store_true')
#parser.add_argument('--safe', action='store_true')

state = MqttState()
client = mqtt.Client(userdata=state)
state.mqtt_client = client
client.on_connect = on_connect
client.on_message = on_message
client.connect("mqtt", 1883)
client.loop_start()

signal.signal(signal.SIGINT, go_down)
signal.signal(signal.SIGTERM, go_down)

# LIMIT = 0
sma_apl.release(wait=False)
print("Wait for 20 seconds...")
time.sleep(20)  # the boiler is now 15 seconds, rest 5 sec (i believe)

MID_NIGHT = int(state.sun['sunrise_unix'] / 86400) * 86400
MORNING_SWITCH=state.sun['sunrise_unix']
EVENING_SWITCH=state.sun['sunset_unix'] - 3600
(_,_,_,_,_,_,_,_,DST) = time.localtime()
LT18h = MID_NIGHT + 17 * 3600 - DST * 3600
if LT18h < EVENING_SWITCH: EVENING_SWITCH = LT18h
ES = time.strftime("%Y-%m-%d %H:%M:%S (LT)",time.localtime(EVENING_SWITCH))
print("EVENING_SWITCH LT", ES)
state.evening_switch = ES

MQTT_LAST_PUBLISH = int(time.time())

# Main program can access state
while True:
	now = int(time.time())
	if now < MORNING_SWITCH:
		if VERBOSE: print("[INFO] Too early, waiting ...")
		time.sleep(10)
		continue
	if now > EVENING_SWITCH:
		print("[INFO] We call it a day!")
		go_down(0,None)
	OK = ms_apl.check_times(now, state)
	if not OK:
		print("ERROR: Data not within time limits")
		print(state)
		sma_apl.release() # waits *at least* 5 seconds
		continue

# put more in the beginning as with CONSUMPTION it would not be sent
	if now > MQTT_LAST_PUBLISH + MQTT_INTERVAL:
		ret = client.publish("APL/json",state.json())
		MQTT_LAST_PUBLISH = now

# the major tests, P1 consumption and battery consumption
	P1_CONSUMPTION = False
	BAT_CONSUMPTION = False
	with state.lock:
		if state.dirty:  # actually, only if something is changed, we need to recalculate things
			if state.P1_consumption > 10: 
				P1_CONSUMPTION = True
				state.dirty = False
			current = state.BMS_current
			if -0.25 < current < 0: current = 0
			USAGE = current * state.BMS_voltage
			if USAGE < 0: # i.e. battery is supplying power
				BAT_CONSUMPTION = True
				state.dirty = False
		else:   # not dirty -> no new info -> no new decisions
			time.sleep(1)
			continue

	if P1_CONSUMPTION or BAT_CONSUMPTION: 
		print(state)
		if P1_CONSUMPTION: print("P1_CONSUMPTION --> limit off")
		if BAT_CONSUMPTION: print("BAT_CONSUMPTION --> limit off")
		sma_apl.release()
		continue

# GENERATION - boiler_using - battery_using - HOUSE = P1_production
# HOUSE = GENERATION - boiler_using - battery_using - P1_production
# NETTO_PRODUCTION = P1_production + battery_using + boiler_using
# HOUSE = GENERATION - NETTO_PRODUCTION
# NEEDED = HOUSE + boiler_in_need * boiler_maxP + battery_in_need * battery_maxP
	GENERATION = 0
	WATT_NEEDED = 0
	APL = 0
	with state.lock:
		if state.dirty:  # actually, only if something is changed, we need to recalculate things
			print("")
			print("=============================================================")
			print(state)
			GENERATION = state.SB36_generation + state.SB15_generation
			GEN15 = state.SB15_generation
			GEN36 = state.SB36_generation
			NETTO_PRODUCTION = state.P1_production + state.battery_using + state.boiler_using
			HOUSE = GENERATION - NETTO_PRODUCTION
			if HOUSE < 0: HOUSE = 0
			WATT_NEEDED = HOUSE
			if state.boiler_in_need: WATT_NEEDED = WATT_NEEDED + state.boiler_maxP
			if state.battery_in_need: WATT_NEEDED = WATT_NEEDED + state.battery_maxP
			print("GENERATION", GENERATION, state.SB36_generation, state.SB15_generation)
			print(state.boiler_in_need, state.boiler_using, state.battery_in_need, state.battery_using)
			print("NEED in HOUSE", HOUSE)
			print("WATT_NEEDED", WATT_NEEDED)
			print("NETTO PRODUCTION", NETTO_PRODUCTION)
			print("WATT USING", HOUSE + state.battery_using + state.boiler_using)
			APL = WATT_NEEDED + WATT_MARGIN
			CURRENT_APL = sma_apl.apl_value()
			print("APL", APL, "Current APL", CURRENT_APL)
			state.dirty = False
			sys.stdout.flush()

			state.mqqt_generation = GENERATION
			state.mqtt_needed = WATT_NEEDED
			state.mqtt_apl = APL
			state.mqtt_apl_set = sma_apl.apl_value()
			state.mqtt_boiler = state.boiler_using
			state.mqtt_battery = state.battery_using
			state.mqtt_house = HOUSE
			state.mqtt_using = HOUSE + state.battery_using + state.boiler_using


	if APL > (3680+1500):
		print("APL is more than maximum generation -> turn APL off")
		sma_apl.release() # waits automatically
		continue
	if not sma_apl.is_set()  and  GENERATION < APL:   # no APL and not enough -> do nothing
		print("no APL and not enough generation -> do nothing")
		time.sleep(5)
		continue
#	if not sma_apl.is_set()  and  GENERATION > (APL + 250):  # switch APL on after margin
	if not sma_apl.is_set()  and  GENERATION > (APL + WATT_MARGIN/2):  # switch APL on above safety margin
		print("APL is not set and enough (APL+250) -> switch on")
		if not args.dry: sma_apl.proc(APL,gen=[GEN15,GEN36]) # waits automatically
		continue
	if not sma_apl.is_set():
		print("APL is not set and GENERATION JUST between APL and APL + 250, can you imagine? -> do nothing")
		time.sleep(5)
		continue

#	if sma_apl.is_set()  and  GENERATION < (APL - 250): # APL is set and not enough -> release APL
	if sma_apl.is_set()  and  GENERATION < (APL - WATT_MARGIN/2): # APL is set and lower than safety margin -> release APL
		print("APL is set and generation too far of current demand -> release APL")
		sma_apl.release() # waits automatically
		continue

#	if sma_apl.is_set()  and  GENERATION < sma_apl.apl_value() - 250:
#		print("APL is set, but generation is not met -> turn APL off")
#		sma_apl.release() # waits automatically
#		continue

	if sma_apl.is_set():  # tweak and refresh
		print("APL is set and enough -> tweak")
		if not args.dry: sma_apl.proc(APL,gen=[GEN15,GEN36]) # waits automatically
		continue

