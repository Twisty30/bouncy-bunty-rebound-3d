// A value that every object has its own of. Godot keeps those in one table, and on Compatibility
// that table only has room for 16 objects (browsers read zeros after that). So there they are
// plain uniforms, and world3d/lite.gd gives an object its own copy of the material.
#ifndef PER_OBJECT
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define PER_OBJECT uniform
#else
#define PER_OBJECT instance uniform
#endif
#endif
