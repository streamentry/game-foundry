# Stripped 2D-only SCons profile for Godot 4.7.2 offline catalog releases.
# Target: shrink iOS/Android mobile binaries from ~67 MB (default template) to < 30 MB
# while preserving 2D Control/CanvasItem rendering, FreeType/HarfBuzz (RTL/Indic/CJK),
# WAV/OGG audio, and local file persistence.
#
# Reference: https://docs.godotengine.org/en/stable/contributing/development/compiling/optimizing_for_size.html

target = "template_release"
debug_symbols = "no"
optimize = "size"
lto = "full"

# Strip 3D, XR, and unused subsystems for flat 2D offline games
disable_3d = "yes"
disable_advanced_gui = "no"
minizip = "yes"

module_basis_universal_enabled = "no"
module_bmp_enabled = "no"
module_camera_enabled = "no"
module_csg_enabled = "no"
module_dds_enabled = "no"
module_enet_enabled = "no"
module_fbx_enabled = "no"
module_gltf_enabled = "no"
module_godot_physics_3d_enabled = "no"
module_gridmap_enabled = "no"
module_hdr_enabled = "no"
module_jolt_physics_enabled = "no"
module_ktx_enabled = "no"
module_mbedtls_enabled = "no"
module_meshoptimizer_enabled = "no"
module_mobile_vr_enabled = "no"
module_multiplayer_enabled = "no"
module_navigation_enabled = "no"
module_noise_enabled = "no"
module_openxr_enabled = "no"
module_raycast_enabled = "no"
module_squish_enabled = "no"
module_tga_enabled = "no"
module_theora_enabled = "no"
module_upnp_enabled = "no"
module_vhacd_enabled = "no"
module_webrtc_enabled = "no"
module_websocket_enabled = "no"
module_webxr_enabled = "no"

# Keep text shaping (Arabic/Hebrew/Devanagari/CJK) and core 2D image/audio codecs
module_freetype_enabled = "yes"
module_msdfgen_enabled = "yes"
module_text_server_adv_enabled = "yes"
module_svg_enabled = "yes"
module_webp_enabled = "yes"
module_ogg_enabled = "yes"
module_vorbis_enabled = "yes"
