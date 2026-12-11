
cmake_minimum_required(VERSION 3.16)

project(CyberGuardMonitor)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 REQUIRED COMPONENTS Core Widgets)
find_package(OpenCV REQUIRED)

# Background monitoring
add_executable(cyberguard_monitor monitor.cpp)

target_link_libraries(cyberguard_monitor
    Qt6::Core
    ${OpenCV_LIBS}
)

# Photo popup
add_executable(cyberguard_popup popup.cpp)

target_link_libraries(cyberguard_popup
    Qt6::Widgets
)
