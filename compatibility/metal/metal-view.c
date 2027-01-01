/* DXMT and GPTK expect a pre-Wine-11 macdrv window record. Create a separate
 * client surface per swap chain; let Wine handle child clipping and moves. */
#include "config.h"
#include "macdrv.h"
#include <pthread.h>
#include <stdio.h>

struct bridge {
    HWND hwnd;
    macdrv_window window;
    macdrv_view old_view, client_view;
    struct macdrv_client_surface *surface;
    struct bridge *next;
};
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static struct bridge *views;
static struct bridge *lookup(HWND hwnd)
{
    struct bridge *b = calloc(1,sizeof(*b));
    if (!b) abort(); /* DXMT dereferences the returned record unconditionally. */
    b->hwnd = hwnd;
#ifdef APPLE_PROBE
    b->window = macdrv_get_cocoa_window(NtUserGetAncestor(hwnd, GA_ROOT),FALSE);
    b->old_view = (macdrv_view)b;
#endif
    b->client_view = (macdrv_view)b;
    return b;
}
static void unlock_record(struct bridge *b)
{
    if (!b->surface) free(b);
}
static macdrv_metal_view create(macdrv_view token, macdrv_metal_device device)
{
    struct bridge *b = (struct bridge *)token;
    struct macdrv_client_surface *s = macdrv_client_surface_create(b->hwnd);
    if (!s) return NULL;
    s->metal_view = macdrv_view_create_metal_view(s->cocoa_view, device);
    if (!s->metal_view) { client_surface_release(&s->client); return NULL; }
    b->surface = s;
    pthread_mutex_lock(&lock);
    b->next = views;
    views = b;
    pthread_mutex_unlock(&lock);
    fprintf(stderr,"DXMT Wine 11: hwnd=%p metal_view=%p\n",b->hwnd,s->metal_view);
    return s->metal_view;
}
static void drop(macdrv_metal_view view)
{
    struct bridge **slot, *b;
    pthread_mutex_lock(&lock);
    for (slot=&views; (b=*slot); slot=&b->next)
        if (b->surface->metal_view == view) { *slot=b->next; break; }
    pthread_mutex_unlock(&lock);
    if (b) { client_surface_release(&b->surface->client); free(b); }
}
#ifdef APPLE_PROBE
extern void OnMainThread(void (^block)(void));
static void display_init(BOOL force)
{
    /* Wine 11 initializes the display list on demand. */
    NtUserGetSystemMetrics(SM_CMONITORS);
}
#define DISPLAY_CALLBACK display_init
#define MAIN_CALLBACK OnMainThread
#else
#define DISPLAY_CALLBACK NULL
#define MAIN_CALLBACK NULL
#endif
__attribute__((visibility("default"))) const struct {
    void (*init)(BOOL);
    typeof(lookup) *get;
    typeof(unlock_record) *release;
    typeof(macdrv_get_cocoa_window) *window;
    typeof(macdrv_create_metal_device) *device;
    typeof(macdrv_release_metal_device) *release_device;
    typeof(create) *make;
    typeof(macdrv_view_get_metal_layer) *layer;
    typeof(drop) *destroy;
    void (*main_thread)(void (^block)(void));
} macdrv_functions = { DISPLAY_CALLBACK, lookup, unlock_record, macdrv_get_cocoa_window,
    macdrv_create_metal_device, macdrv_release_metal_device, create,
    macdrv_view_get_metal_layer, drop, MAIN_CALLBACK };
