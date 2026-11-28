#include <stdio.h>
#include <proto/exec.h>

int main(void)
{
	printf("Hello from native GCC %s on Kickstart %d.%d\n", __VERSION__,
	       SysBase->LibNode.lib_Version, SysBase->SoftVer);
	return 0;
}
