set(Protobuf_USE_STATIC_LIBS ON)

find_package(protobuf CONFIG QUIET)
if(NOT protobuf_FOUND)
    find_package(Protobuf REQUIRED)
endif()

protobuf_generate(
    LANGUAGE cpp
    OUT_VAR PROTO_FILES
    PROTOS sasl.proto authrequest.proto authresponse.proto)

# protobuf_generate() omits CODEGEN, which the codegen target needs.
set(PROTO_STAMP "${CMAKE_CURRENT_BINARY_DIR}/authproto.codegen.stamp")
add_custom_command(
    OUTPUT "${PROTO_STAMP}"
    COMMAND ${CMAKE_COMMAND} -E touch "${PROTO_STAMP}"
    DEPENDS ${PROTO_FILES}
    CODEGEN
    VERBATIM)
add_custom_target(authproto_codegen ALL DEPENDS "${PROTO_STAMP}")

add_library(authproto ${PROTO_FILES})
set(PROTO_HDR_PATH ${CMAKE_CURRENT_BINARY_DIR} PARENT_SCOPE)
target_link_libraries(authproto PUBLIC protobuf::libprotobuf)
