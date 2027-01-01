/* Vissim/DXMT 0.81: a CPU-readback staging texture has no bound view.
 * The matching typeless resource provides DXMT's packed 4-byte D24S8 path.
 * Leave actual GPU depth targets and depth/stencil views typed. */
#define COBJMACROS
#include <windows.h>
#include <d3d11.h>
static typeof(((ID3D11DeviceVtbl *)0)->CreateTexture2D) texture;
static void report(const char *label, UINT a, UINT b, UINT code) {
    DWORD n; char buf[196];int len=wsprintfA(buf,"Vissim DXMT: %s %u x %u status=%08x\r\n",label,a,b,code);
    WriteFile(GetStdHandle(STD_ERROR_HANDLE),buf,len,&n,NULL);
}
static HRESULT WINAPI compatible(ID3D11Device *dev,const D3D11_TEXTURE2D_DESC *desc,
    const D3D11_SUBRESOURCE_DATA *data,ID3D11Texture2D **out) {
    HRESULT hr;
    if (desc && desc->Format==DXGI_FORMAT_D24_UNORM_S8_UINT && desc->Usage==D3D11_USAGE_STAGING &&
        !desc->BindFlags && (desc->CPUAccessFlags & D3D11_CPU_ACCESS_READ) && desc->SampleDesc.Count==1) {
        D3D11_TEXTURE2D_DESC d=*desc;
        d.Format=DXGI_FORMAT_R24G8_TYPELESS;
        hr=texture(dev,&d,data,out);
        report("D24S8 readback via R24G8_TYPELESS",d.Width,d.Height,hr);
        return hr;
    }
    hr=texture(dev,desc,data,out);
    if (FAILED(hr) && desc) report("texture format / usage",desc->Format,desc->Usage,hr);
    return hr;
}
__declspec(dllexport) HRESULT WINAPI D3D11CreateDevice(IDXGIAdapter *ad,D3D_DRIVER_TYPE type,HMODULE sw,UINT flags,
        const D3D_FEATURE_LEVEL *levels,UINT count,UINT sdk,ID3D11Device **dev,D3D_FEATURE_LEVEL *fl,ID3D11DeviceContext **ctx) {
    HMODULE impl=LoadLibraryExW(L"dxmt11.dll",NULL,LOAD_LIBRARY_SEARCH_SYSTEM32);
    typeof(&D3D11CreateDevice) factory=impl?(void*)GetProcAddress(impl,"D3D11CreateDevice"):NULL;
    if (!factory) {report("missing DXMT",0,0,GetLastError());return E_FAIL;}
    HRESULT hr=factory(ad,type,sw,flags,levels,count,sdk,dev,fl,ctx);
    report("create device",flags,count,hr);
    if (SUCCEEDED(hr) && dev && *dev) {
        ID3D11DeviceVtbl *methods=(ID3D11DeviceVtbl *)(*dev)->lpVtbl;
        DWORD old;
        if (!texture && VirtualProtect(&methods->CreateTexture2D,sizeof(texture),PAGE_READWRITE,&old)) {
            texture=methods->CreateTexture2D;
            methods->CreateTexture2D=compatible;
            VirtualProtect(&methods->CreateTexture2D,sizeof(texture),old,&old);
        }
    }
    return hr;
}
