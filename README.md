# SMA-adaptive-power-limit
Tweak power output of SMA inverter to needs (via MQTT receiving info from P1 poort, boiler, battery)

This is a bit of a software 'dump' containing my first efforts to steer the power output of two SMA inverters I have. We have solar panels obviously, an electrical boiler, and a home battery. The program reads via MQTT all status info (P1 port, solar output power, battery and boiler needs) and tries to steer the power limit of the two SMA converters. Your situation will differ **significantly** to say the least. You can use this software as inspiration.

Python code to send the Modbus command to change the power output of the inverter can be found in sma_apl.py.
minimal example: (percentfix2 is percentage you want times 100, so 10000 is 100%)
```
from pymodbus.client import ModbusTcpClient
MODBUS_PORT = 502
UNIT_ID = 3  # SMA default unit ID
ACTIVE_POWER_LIMIT_REGISTER = 40023
client = ModbusTcpClient(INVERTER_IP, port=MODBUS_PORT)
client.connect()
result = client.write_register(ACTIVE_POWER_LIMIT_REGISTER, percentfix2, slave=UNIT_ID)
client.close()
```


This software is provided 'as is,' without warranty of any kind, express or implied, including but not limited to the warranties of merchantability, fitness for a particular purpose, and noninfringement. In no event shall the authors or copyright holders be liable for any claim, damages, or other liability arising from the use of the software.
