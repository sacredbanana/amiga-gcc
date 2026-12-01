#include <iostream>
#include <string>
#include <vector>
#include <algorithm>

int main()
{
	std::vector<std::string> v = { "native", "g++", "on", "AmigaOS" };
	std::sort(v.begin(), v.end());
	for (const auto &s : v)
		std::cout << s << ' ';
	std::cout << std::endl;
	return 0;
}
