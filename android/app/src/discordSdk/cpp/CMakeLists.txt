# Prism's bridge to the Discord Social SDK (C++ API, discordpp.h), built
# only when android/app/libs/discord_partner_sdk.aar is present.
cmake_minimum_required(VERSION 3.22.1)
project(prism_discord CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(discord_partner_sdk REQUIRED CONFIG)

add_library(prism_discord SHARED prism_discord.cpp)
target_link_libraries(prism_discord discord_partner_sdk::discord_partner_sdk log)
