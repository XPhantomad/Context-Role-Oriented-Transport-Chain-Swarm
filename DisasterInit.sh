#!/bin/bash

source ~/ros_ws/install/setup.bash
ros2 topic pub --once /Disaster/cmd_led argos3_ros2_bridge/msg/Led "{color: "yellow", mode: "SINGLE", index: 12}"
