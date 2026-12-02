// BeeShell Guardian — Windows xizmati (SYSTEM huquqida).
// Kompyuter yonganda avtomatik ishga tushadi va beeshell.exe --student ilovasini
// faol foydalanuvchi seansida doim tirik saqlaydi. O'quvchi uni o'chira olmaydi:
// ilova SYSTEM tokeni bilan ishga tushiriladi, yopilsa — xizmat uni qayta ochadi.
//
// Buyruqlar:  guardian.exe install   |  guardian.exe uninstall
// SCM chaqirganda — xizmat sifatida ishlaydi.

#include <windows.h>
#include <wtsapi32.h>
#include <userenv.h>
#include <string>

#pragma comment(lib, "advapi32.lib")
#pragma comment(lib, "wtsapi32.lib")
#pragma comment(lib, "userenv.lib")

static const wchar_t* kServiceName = L"BeeShellGuardian";
static const wchar_t* kDisplayName = L"BeeShell Guardian";

static SERVICE_STATUS_HANDLE g_statusHandle = nullptr;
static SERVICE_STATUS g_status = {};
static HANDLE g_stopEvent = nullptr;

// guardian.exe yonidagi beeshell.exe to'liq yo'lini qaytaradi.
static std::wstring AgentPath() {
    wchar_t buf[MAX_PATH];
    GetModuleFileNameW(nullptr, buf, MAX_PATH);
    std::wstring p(buf);
    size_t slash = p.find_last_of(L"\\/");
    std::wstring dir = (slash == std::wstring::npos) ? L"" : p.substr(0, slash + 1);
    return dir + L"beeshell.exe";
}

// Faol seansda SYSTEM tokeni bilan beeshell.exe --student ishga tushiradi.
static HANDLE LaunchAgent() {
    DWORD sessionId = WTSGetActiveConsoleSessionId();
    if (sessionId == 0xFFFFFFFF) return nullptr;

    HANDLE procToken = nullptr;
    if (!OpenProcessToken(GetCurrentProcess(), TOKEN_DUPLICATE | TOKEN_QUERY | TOKEN_ASSIGN_PRIMARY | TOKEN_ADJUST_DEFAULT | TOKEN_ADJUST_SESSIONID, &procToken))
        return nullptr;

    HANDLE dupToken = nullptr;
    HANDLE result = nullptr;
    if (DuplicateTokenEx(procToken, MAXIMUM_ALLOWED, nullptr, SecurityIdentification, TokenPrimary, &dupToken)) {
        if (SetTokenInformation(dupToken, TokenSessionId, &sessionId, sizeof(sessionId))) {
            LPVOID env = nullptr;
            CreateEnvironmentBlock(&env, dupToken, FALSE);

            std::wstring agent = AgentPath();
            std::wstring cmd = L"\"" + agent + L"\" --student";

            STARTUPINFOW si = {};
            si.cb = sizeof(si);
            si.lpDesktop = (LPWSTR)L"winsta0\\default";
            PROCESS_INFORMATION pi = {};

            wchar_t* cmdBuf = _wcsdup(cmd.c_str());
            BOOL ok = CreateProcessAsUserW(
                dupToken, agent.c_str(), cmdBuf, nullptr, nullptr, FALSE,
                CREATE_UNICODE_ENVIRONMENT | CREATE_NO_WINDOW, env, nullptr, &si, &pi);
            free(cmdBuf);
            if (env) DestroyEnvironmentBlock(env);
            if (ok) {
                CloseHandle(pi.hThread);
                result = pi.hProcess; // chaqiruvchi yopadi
            }
        }
        CloseHandle(dupToken);
    }
    CloseHandle(procToken);
    return result;
}

static DWORD WINAPI Watchdog(LPVOID) {
    HANDLE child = nullptr;
    DWORD lastSession = 0xFFFFFFFF;
    while (WaitForSingleObject(g_stopEvent, 0) != WAIT_OBJECT_0) {
        DWORD session = WTSGetActiveConsoleSessionId();
        bool alive = child && WaitForSingleObject(child, 0) == WAIT_TIMEOUT;
        bool sessionChanged = session != lastSession;

        if (!alive || sessionChanged) {
            if (child) { TerminateProcess(child, 0); CloseHandle(child); child = nullptr; }
            if (session != 0xFFFFFFFF) {
                child = LaunchAgent();
                lastSession = session;
            }
        }
        WaitForSingleObject(g_stopEvent, 1500);
    }
    if (child) CloseHandle(child);
    return 0;
}

static void SetState(DWORD state) {
    g_status.dwCurrentState = state;
    g_status.dwControlsAccepted = (state == SERVICE_RUNNING) ? SERVICE_ACCEPT_STOP | SERVICE_ACCEPT_SHUTDOWN : 0;
    SetServiceStatus(g_statusHandle, &g_status);
}

static void WINAPI ServiceCtrl(DWORD ctrl) {
    if (ctrl == SERVICE_CONTROL_STOP || ctrl == SERVICE_CONTROL_SHUTDOWN) {
        SetState(SERVICE_STOP_PENDING);
        SetEvent(g_stopEvent);
    }
}

static void WINAPI ServiceMain(DWORD, LPWSTR*) {
    g_statusHandle = RegisterServiceCtrlHandlerW(kServiceName, ServiceCtrl);
    if (!g_statusHandle) return;
    g_status.dwServiceType = SERVICE_WIN32_OWN_PROCESS;
    SetState(SERVICE_START_PENDING);
    g_stopEvent = CreateEventW(nullptr, TRUE, FALSE, nullptr);
    SetState(SERVICE_RUNNING);

    HANDLE th = CreateThread(nullptr, 0, Watchdog, nullptr, 0, nullptr);
    WaitForSingleObject(g_stopEvent, INFINITE);
    if (th) WaitForSingleObject(th, 5000);
    SetState(SERVICE_STOPPED);
}

// ---- o'rnatish / o'chirish ----
static int Install() {
    wchar_t path[MAX_PATH];
    GetModuleFileNameW(nullptr, path, MAX_PATH);
    SC_HANDLE scm = OpenSCManagerW(nullptr, nullptr, SC_MANAGER_ALL_ACCESS);
    if (!scm) return 1;
    SC_HANDLE svc = CreateServiceW(
        scm, kServiceName, kDisplayName, SERVICE_ALL_ACCESS,
        SERVICE_WIN32_OWN_PROCESS, SERVICE_AUTO_START, SERVICE_ERROR_NORMAL,
        path, nullptr, nullptr, nullptr, nullptr, nullptr);
    if (!svc) {
        svc = OpenServiceW(scm, kServiceName, SERVICE_ALL_ACCESS);
    }
    if (svc) {
        // avtomatik qayta ishga tushirish siyosati
        SERVICE_FAILURE_ACTIONSW fa = {};
        SC_ACTION actions[3] = {
            {SC_ACTION_RESTART, 2000}, {SC_ACTION_RESTART, 2000}, {SC_ACTION_RESTART, 5000}};
        fa.dwResetPeriod = 86400;
        fa.cActions = 3;
        fa.lpsaActions = actions;
        ChangeServiceConfig2W(svc, SERVICE_CONFIG_FAILURE_ACTIONS, &fa);
        StartServiceW(svc, 0, nullptr);
        CloseServiceHandle(svc);
    }
    CloseServiceHandle(scm);
    return 0;
}

static int Uninstall() {
    SC_HANDLE scm = OpenSCManagerW(nullptr, nullptr, SC_MANAGER_ALL_ACCESS);
    if (!scm) return 1;
    SC_HANDLE svc = OpenServiceW(scm, kServiceName, SERVICE_ALL_ACCESS);
    if (svc) {
        SERVICE_STATUS st = {};
        ControlService(svc, SERVICE_CONTROL_STOP, &st);
        Sleep(1500);
        DeleteService(svc);
        CloseServiceHandle(svc);
    }
    CloseServiceHandle(scm);
    return 0;
}

int wmain(int argc, wchar_t** argv) {
    if (argc >= 2) {
        std::wstring a = argv[1];
        if (a == L"install") return Install();
        if (a == L"uninstall") return Uninstall();
    }
    SERVICE_TABLE_ENTRYW table[] = {
        {(LPWSTR)kServiceName, ServiceMain}, {nullptr, nullptr}};
    if (!StartServiceCtrlDispatcherW(table)) {
        // interaktiv ishga tushsa — hech narsa qilmaymiz
        return 0;
    }
    return 0;
}
