# Assisted-by: LLM Sonnet 5.5 free version

import os
import subprocess
import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor

## OLD version
# print(os.getcwd())
# # start webapp 
# threading.Thread(target=lambda: subprocess.run(["python3", os.getcwd() + "/webapp/swarmDisplay.py"])).start()

# numberOfRobots = 7
# for i in range(numberOfRobots):
#     robotName = "fb_"+str(numberOfRobots-1-i)
#     print("start " + robotName)
#     time.sleep(2)
#     # start Swarm Element Loop
#     threading.Thread(target=lambda: subprocess.run(["julia", os.getcwd() + "/swarmElementLoop/disasterRelayChain/main.jl", robotName])).start()
#     time.sleep(13) # TODO: wait until ready
#     # start Single Robot Loop 
#     threading.Thread(target=lambda: subprocess.run(["python3", os.getcwd() + "/singleRobotLoop/main.py", robotName, "configTransportChain.ini"])).start()
#     time.sleep(2)
#     # start Messages Component
#     threading.Thread(target=lambda: subprocess.run(["python3", os.getcwd() + "/messagesComponent/mainRelayChain.py", robotName])).start()
#     time.sleep(1)  


BASE = os.getcwd()
NUM_ROBOTS = 14
procs = []  # for clean exit


def start(cmd):
    p = subprocess.Popen(cmd)  # starts only, does not block
    procs.append(p)
    return p


def wait_until_ready(robot_name, timeout=60):
    # TODO: wait until precompilation is ready
    time.sleep(13)


def start_robot(robot_name):
    print("start " + robot_name)
    start(["julia", f"{BASE}/swarmElementLoop/disasterRelayChain/main.jl", robot_name])
    wait_until_ready(robot_name)
    start(["python3", f"{BASE}/singleRobotLoop/main.py", robot_name, "config/configTransportChain.ini"])
    time.sleep(2)
    start(["python3", f"{BASE}/messagesComponent/mainRelayChain.py", robot_name])


start(["python3", f"{BASE}/webapp/swarmDisplay.py"])

names = [f"fb_{NUM_ROBOTS - 1 - i}" for i in range(NUM_ROBOTS)]
with ThreadPoolExecutor(max_workers=NUM_ROBOTS) as executor:
    list(executor.map(start_robot, names))  # list() fforwards exceptions 

try:
    for p in procs:
        p.wait()
except KeyboardInterrupt:
    for p in procs:
        p.terminate()