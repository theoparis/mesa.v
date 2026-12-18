#ifndef __gl_h_
#define __gl_h_

/* Compatibility <GL/gl.h> wrapper over Khronos <GL/glcorearb.h> + <GL/glext.h>,
 * defining standard OpenGL 1.x compatibility constants and entry points that
 * mesa/glvnd/sokol consumers expect from <GL/gl.h>. */

#ifndef GLAPI
#define GLAPI extern
#endif
#ifndef APIENTRY
#define APIENTRY
#endif
#ifndef APIENTRYP
#define APIENTRYP APIENTRY *
#endif

/* glcorearb.h only declares entry points when this is set; without it
 * clients that include <GL/gl.h> (rather than glext.h) get implicit
 * declarations for glGetString and friends. */
#ifndef GL_GLEXT_PROTOTYPES
#define GL_GLEXT_PROTOTYPES 1
#endif
#include <GL/glcorearb.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Legacy GL 1.x compatibility constants omitted from glcorearb.h */
#ifndef GL_MODELVIEW
#define GL_MODELVIEW                      0x1700
#endif
#ifndef GL_PROJECTION
#define GL_PROJECTION                     0x1701
#endif
#ifndef GL_MATRIX_MODE
#define GL_MATRIX_MODE                    0x0BA0
#endif
#ifndef GL_LUMINANCE
#define GL_LUMINANCE                      0x1909
#endif
#ifndef GL_CLAMP
#define GL_CLAMP                          0x2900
#endif
#ifndef GL_VERTEX_ARRAY
#define GL_VERTEX_ARRAY                   0x8074
#endif
#ifndef GL_COLOR_ARRAY
#define GL_COLOR_ARRAY                    0x8076
#endif
#ifndef GL_TEXTURE_COORD_ARRAY
#define GL_TEXTURE_COORD_ARRAY            0x8078
#endif
#ifndef GL_CURRENT_BIT
#define GL_CURRENT_BIT                    0x00000001
#define GL_ALL_ATTRIB_BITS                0xFFFFFFFF
#endif

/* Legacy GL 1.x fixed-function declarations */
GLAPI void APIENTRY glMatrixMode(GLenum mode);
GLAPI void APIENTRY glLoadIdentity(void);
GLAPI void APIENTRY glLoadMatrixf(const GLfloat *m);
GLAPI void APIENTRY glPushMatrix(void);
GLAPI void APIENTRY glPopMatrix(void);
GLAPI void APIENTRY glOrtho(GLdouble left, GLdouble right, GLdouble bottom, GLdouble top, GLdouble zNear, GLdouble zFar);
GLAPI void APIENTRY glBegin(GLenum mode);
GLAPI void APIENTRY glEnd(void);
GLAPI void APIENTRY glVertex2f(GLfloat x, GLfloat y);
GLAPI void APIENTRY glVertex3f(GLfloat x, GLfloat y, GLfloat z);
GLAPI void APIENTRY glVertex4f(GLfloat x, GLfloat y, GLfloat z, GLfloat w);
GLAPI void APIENTRY glColor3f(GLfloat red, GLfloat green, GLfloat blue);
GLAPI void APIENTRY glColor4f(GLfloat red, GLfloat green, GLfloat blue, GLfloat alpha);
GLAPI void APIENTRY glColor4ub(GLubyte red, GLubyte green, GLubyte blue, GLubyte alpha);
GLAPI void APIENTRY glTexCoord2f(GLfloat s, GLfloat t);
GLAPI void APIENTRY glEnableClientState(GLenum array);
GLAPI void APIENTRY glDisableClientState(GLenum array);
GLAPI void APIENTRY glVertexPointer(GLint size, GLenum type, GLsizei stride, const void *pointer);
GLAPI void APIENTRY glColorPointer(GLint size, GLenum type, GLsizei stride, const void *pointer);
GLAPI void APIENTRY glTexCoordPointer(GLint size, GLenum type, GLsizei stride, const void *pointer);
GLAPI void APIENTRY glPushAttrib(GLbitfield mask);
GLAPI void APIENTRY glPopAttrib(void);

#ifdef __cplusplus
}
#endif

#ifndef GL_GLEXT_LEGACY
#include <GL/glext.h>
#endif

#endif /* __gl_h_ */
