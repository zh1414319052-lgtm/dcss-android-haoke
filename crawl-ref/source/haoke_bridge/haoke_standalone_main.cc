#include <cstdio>
#include <cstring>
#include <string>
#include <vector>

#ifdef _WIN32
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <windows.h>
#include <direct.h>
#include <shellapi.h>
#endif

extern int haoke_dcss_main(int argc, char *argv[]);

int main(int argc, char *argv[])
{
#ifdef _WIN32
    // Convert Win32 UTF-16 command line strictly to UTF-8 so Chinese paths work in DCSS!
    int wargc = 0;
    LPWSTR *wargv = CommandLineToArgvW(GetCommandLineW(), &wargc);
    if (wargv && wargc > 0)
    {
        std::vector<std::string> utf8_args;
        utf8_args.reserve((size_t)wargc);
        for (int i = 0; i < wargc; ++i)
        {
            if (i + 1 < wargc && wcscmp(wargv[i], L"-dir") == 0)
                _wchdir(wargv[i + 1]);
            int n = WideCharToMultiByte(CP_UTF8, 0, wargv[i], -1, nullptr, 0, nullptr, nullptr);
            std::string s((n > 1) ? (size_t)(n - 1) : 0, '\0');
            if (n > 1)
                WideCharToMultiByte(CP_UTF8, 0, wargv[i], -1, &s[0], n, nullptr, nullptr);
            utf8_args.push_back(std::move(s));
        }
        LocalFree(wargv);
        std::vector<char *> uargv;
        uargv.reserve(utf8_args.size() + 1);
        for (auto &a : utf8_args)
            uargv.push_back(&a[0]);
        uargv.push_back(nullptr);
        return haoke_dcss_main((int)utf8_args.size(), uargv.data());
    }
#endif
    return haoke_dcss_main(argc, argv);
}
