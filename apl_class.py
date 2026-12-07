#!/usr/bin/env python 

import time
import json
import sys
import os
import threading
from datetime import datetime

class MqttState:
	def __init__(self):
		self.mqtt_client = None
		self.lock = threading.Lock()
		self.dirty = True
		self.BMS_SOC = 0.0
		self.BMS_current = 0.0  # positive = charging
		self.BMS_voltage = 0.0  
		self.BMS_timestamp = 0

		self.battery_in_need = False
		self.battery_using = 0
		self.battery_maxP = 1500

		self.boiler_temperature = 0.0
		self.boiler_heating = False
		self.boiler_timestamp = 0
		self.boiler_in_need = False
		self.boiler_using = 0
		self.boiler_maxP = 1200

		self.P1_consumption = 0.0
		self.P1_production = 0.0
		self.P1_timestamp = 0

		self.SB36_generation = 0.0
		self.SB15_generation = 0.0
		self.SMA_timestamp = 0

		self.sun = None
#		self.limit = 9999
#		self.limit_timestamp = 0
		self.APL_set = 0

		self.mqqt_generation = 0
		self.mqtt_needed = 0
		self.mqtt_apl = 0
		self.mqtt_boiler = 0
		self.mqtt_battery = 0
		self.mqtt_house = 0
		self.mqtt_using = 0
		self.mqtt_apl_set = 0

		self.evening_switch = ""

	def clear(self):
		print("INFO: clearing state because of exit")
		with self.lock:
			self.mqtt_apl = 0
			self.mqtt_using = 0
			self.mqtt_apl_set = 0
			self.mqtt_needed = 0

	def json(self):
		with self.lock:
			d = { "battery_in_need": self.battery_in_need, "battery_using": self.battery_using, 
					"boiler_in_need": self.boiler_in_need, "boiler_using": self.boiler_using,
					"battery_soc": self.BMS_SOC, "boiler_temperature": self.boiler_temperature,
					"mqqt_generation": self.mqqt_generation, "mqtt_apl": self.mqtt_apl,
					"mqtt_boiler": self.mqtt_boiler, "mqtt_battery": self.mqtt_battery,
					"mqtt_house": self.mqtt_house, "mqtt_using": self.mqtt_using,
					"mqtt_apl_set": self.mqtt_apl_set, "evening_switch": self.evening_switch
				}

		return json.dumps(d, indent=4)

#	def limit_off(self):
#		print("in limit_off")
#		self.limit = 0
#		v = sma_utils.read_power_limit()
#		print("limit is set to", v)
#		sma_utils.limit_off()
#		sma_utils.set_power_limit(1500)

#	def set_limit(self, cut):
#		print("in set_limit")
#		v = sma_utils.read_power_limit()
#		print("limit is set to", v)
#		new = 1500 - cut
#		if new < 0: new = 0
#		sma_utils.set_power_limit(new)

	def __str__(self):
		dt = datetime.fromtimestamp(self.P1_timestamp)
		date = dt.strftime("%Y-%m-%d %H:%M:%S")

		return (f"Date/Time={date}\n"
			f"  BMS: SOC={self.BMS_SOC:.1f}% current={self.BMS_current:.2f}A "
			f"voltage={self.BMS_voltage:.2f}V \n"
			f"  battery: in_need={self.battery_in_need} using={self.battery_using}W "
			f"maxP={self.battery_maxP}W\n"
			f"  boiler: temp={self.boiler_temperature:.1f}°C heating={self.boiler_heating} in_need={self.boiler_in_need} "
			f"using={self.boiler_using}W maxP={self.boiler_maxP}W\n"
			f"  P1: consumption={self.P1_consumption:.0f}W production={self.P1_production:.0f}W "
			f"\n"
			f"  SMA: SB36={self.SB36_generation:.0f}W SB15={self.SB15_generation:.0f}W "
			f"\n"
			f")"
			)
