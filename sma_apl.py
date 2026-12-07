#!/usr/bin/env python

from pymodbus.client import ModbusTcpClient
import time

SB36_IP = "192.168.2.13"
SB15_IP = "192.168.2.26"
MODBUS_PORT = 502
UNIT_ID = 3  # SMA default unit ID
ACTIVE_POWER_LIMIT_REGISTER = 40023 # WO, 1 word, fix2, %, THIS IS THE ONE!

LAST_SET_TIME = 0
LAST_SET_VALUE = 10000
MAX_PROC = 0
SMA_SETTLING_TIME = 30 # after set_power_limit 
HYSTERESIS = 120 # wait a bit before changing again (-> oven en fornuis geknipper)
MIN_FRAC = 0.05

def set_power_limit(INVERTER_IP, percentfix2):

    client = ModbusTcpClient(INVERTER_IP, port=MODBUS_PORT)
    try:
        if not client.connect():
            print("Failed to connect to inverter")
            return False
        print(f"Connected to inverter at {INVERTER_IP}")
        # Write single register
        result = client.write_register(ACTIVE_POWER_LIMIT_REGISTER, percentfix2, slave=UNIT_ID)
        if result.isError():
            print(f"Error writing to register: {result}")
            return False
        else:
            print(f"Successfully set power limit to {percentfix2/100} percent")
            return True
    except Exception as e:
        print(f"Error: {e}")
        return False
    finally:
        client.close()

def is_set():
	global LAST_SET_VALUE

	if LAST_SET_VALUE < 10000:
		return True
	else:
		return False

def apl_value():
	global LAST_SET_VALUE

	if LAST_SET_VALUE < 10000:
		return LAST_SET_VALUE * (3680 + 1500) / 10000
	else:
		return (3680 + 1500)

def release(wait=True):
	global LAST_SET_TIME
	global LAST_SET_VALUE
	global MAX_PROC

	print("In APL release:")
	now = int(time.time())

	if LAST_SET_VALUE == 10000: # already released
		if wait: time.sleep(5)  #  release should take some time ?
		return

	LAST_SET_TIME = now
	LAST_SET_VALUE = 10000
	MAX_PROC = 0
	set_power_limit(SB36_IP, LAST_SET_VALUE)
	set_power_limit(SB15_IP, LAST_SET_VALUE)
	if wait: time.sleep(SMA_SETTLING_TIME)

# def kill(KILL):
# 	TOTAL = 3680 + 1500
# 	FRAC = KILL / TOTAL
# 	print("in kill FRAC:", FRAC)

def proc(PROC,gen=[]):
	global LAST_SET_VALUE
	global LAST_SET_TIME
	global MAX_PROC 

	if PROC > MAX_PROC: MAX_PROC =  PROC
	now = int(time.time())
	if now < LAST_SET_TIME + HYSTERESIS:
		print("In APL set production: WAITING %d secs" % HYSTERESIS, now-LAST_SET_TIME)
		print("In APL set production: asked for", PROC, "max requested:", MAX_PROC)
		print("In APL set production: current value", apl_value())
		time.sleep(5)
		return

	if len(gen) != 0:
		print("In APL set production: generations", gen[0], gen[1])

	if PROC > 3600: # SB15 in 1500 watt mode, means SB36 around 2100 (1/0.72 more)
		TOTAL = 3680 + 1500
		FRAC = MAX_PROC / TOTAL
		if FRAC < MIN_FRAC: FRAC = MIN_FRAC
		if FRAC > 1: FRAC = 1.0
		v = round(FRAC * 100 * 100)
		delta = 200  # 2% of TOTAL is about 100 Watt
		if (LAST_SET_VALUE - delta < v < LAST_SET_VALUE + delta)  and  (now < LAST_SET_TIME + 300):
			print("new set value within 100 Watt", FRAC*TOTAL, "last set:", LAST_SET_VALUE/10000*TOTAL)
			print("and last write less than 300 seconds ago",now-LAST_SET_TIME)
			time.sleep(5)
			return
		print("In SMA_proc, WRITING", FRAC*TOTAL)
		LAST_SET_VALUE = v
		LAST_SET_TIME = now
		MAX_PROC = 0
		set_power_limit(SB36_IP, v)
		set_power_limit(SB15_IP, v)
		time.sleep(SMA_SETTLING_TIME)
		return

# here we are in a lower regime

# FOR SETTING LAST_SET_VALUE & decide whether to update
	TOTAL = 3680 + 1500
	FRAC = MAX_PROC / TOTAL
	if FRAC < MIN_FRAC: FRAC = MIN_FRAC
	if FRAC > 1: FRAC = 1.0
	v = round(FRAC * 100 * 100)

	delta = 200  # 2% of TOTAL is about 100 Watt
	if (LAST_SET_VALUE - delta < v < LAST_SET_VALUE + delta)  and  (now < LAST_SET_TIME + 300):
		print("new set value within 100 Watt", FRAC*TOTAL, "last set:", LAST_SET_VALUE/10000*TOTAL)
		print("and last write less than 300 seconds ago",now-LAST_SET_TIME)
		time.sleep(5)
		return

	LAST_SET_VALUE = v
	LAST_SET_TIME = now

	PROC1 = MAX_PROC * 0.4186
	PROC2 = MAX_PROC * 0.5814
	MAX_PROC = 0

	FRAC1 = PROC1 / 1500
	FRAC2 = PROC2 / 3680
	if FRAC1 < MIN_FRAC: FRAC1 = MIN_FRAC
	if FRAC2 < MIN_FRAC: FRAC2 = MIN_FRAC
	if FRAC1 > 1: FRAC1 = 1
	if FRAC2 > 1: FRAC2 = 1
	v1 = round(FRAC1 * 100 * 100)
	v2 = round(FRAC2 * 100 * 100)
	set_power_limit(SB15_IP, v1)
	set_power_limit(SB36_IP, v2)
	time.sleep(SMA_SETTLING_TIME)
