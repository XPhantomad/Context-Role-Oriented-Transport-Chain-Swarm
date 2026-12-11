import json
import threading
import time
import re
from utils.robotSupervisor import *
import rclpy
import socket
import sys
from pathlib import Path
from types import SimpleNamespace
from dataclasses import dataclass

@dataclass(frozen=True)
class Message:
    id: int
    name: str
    color: str

name = sys.argv[1]
number = re.findall(r'\d+', name)

CONFIG = Path(__file__).resolve().parents[1] / "config" / "messages.json"   # Pfad anpassen
MESSAGES = {key: Message(**m) for key, m in json.loads(CONFIG.read_text(encoding="utf-8")).items()}
Msg = SimpleNamespace(**MESSAGES)  


global addr, udpClientSocket, bufferSize
start = False
addr = None
bufferSize = 1024
HOST = "127.0.0.1"  # Standard loopback interface address (localhost)
PORT = 2000+int(number[0])*2+1  # Port to listen on (non-privileged ports are > 1023)
addrPort = (HOST,PORT)

#Message Types Disaster Relay Chain
DETECTABLE = (
    Msg.Disaster,
    Msg.BaseStation,
    Msg.Connector,
    Msg.RelayChainIncomplete,
    Msg.RelayChainComplete,
    Msg.InformedExplorer,
    Msg.Observer
)
# Map of colors and according messages to reduce the IF-cascade for message interpretation
MSG_BY_COLOR = {m.color: m for m in DETECTABLE}

# run robotSupervisor-Node
rclpy.init(args=None)
robotSupervisor = RobotMessage(name)
threading.Thread(target=lambda: rclpy.spin(robotSupervisor)).start()

# Socket for Connection to Webapp
udpClientSocket= socket.socket(socket.AF_INET, socket.SOCK_STREAM) 
udpClientSocket.connect(addrPort)

def getAngleDif(a,b):
    return math.pi - abs(abs(a - b) - math.pi); 

def getGlobalCoordinates(blobAngle, blobDistance):
    angle = blobAngle + robotSupervisor.getTheta()
    yPos = math.sin(angle) * (blobDistance / 100)
    xPos = math.cos(angle) * (blobDistance / 100)
    xAbs = round(robotSupervisor.getxPos() + xPos, 2)
    yAbs = round(robotSupervisor.getyPos() + yPos, 2)
    return xAbs, yAbs

blobs_old = []
messageList_old = []
# ##### MAPE-Loop
while(True):
    #start = time.time()
    blobs = robotSupervisor.getBlobs()
    if blobs_old != [] and blobs == []: #send a last nothing message, before stop sending
        print("last message")
        udpClientSocket.send(str.encode(json.dumps([[Msg.Nothing.name, 0, 0]])+ "\n"))
    
    messageList = []
    if blobs != []:

        for blob in blobs:
            # interpret the blobs to messages
            xAbs, yAbs = getGlobalCoordinates(blob.angle, blob.distance)
            msg = MSG_BY_COLOR.get(blob.color)
            if msg:
                messageList.append([msg.name, xAbs, yAbs])
            
        if messageList == []:                      
            messageList.append([Msg.Nothing.name, 0, 0])

        udpClientSocket.send(str.encode(json.dumps(messageList)+ "\n"))  
    blobs_old = blobs
    
    # end = time.time()
    # with open("timeMSG.txt", "a", encoding="utf-8") as f:
    #     f.write("time:"+ str(end-start)+"\n")
    
    time.sleep(0.1)

robotSupervisor.destroy_node()
rclpy.shutdown()

