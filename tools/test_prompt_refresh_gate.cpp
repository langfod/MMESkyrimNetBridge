#include "../include/PromptRefreshGate.h"
#include <cassert>
#include <thread>
#include <vector>
#include <iostream>
int main(){
 MME::PromptRefresh::Gate gate;
 auto token=gate.Begin(1,7);assert(token>0);
 std::vector<std::thread> tasks;
 for(int i=0;i<24;i++) tasks.emplace_back([&]{assert(gate.Begin(1,7)==0);});
 for(auto& t:tasks)t.join();
 assert(gate.End(1,token,7,true)==1);
 assert(gate.Begin(1,7)==0);
 assert(gate.End(1,token,7,false)==2);
 auto newer=gate.Begin(1,7);assert(newer>0 && newer!=token);
 assert(gate.End(1,token,7,false)==-1);
 assert(gate.End(1,newer,7,false)==0);
 auto old=gate.Begin(1,7);gate.Reset(8);
 auto fresh=gate.Begin(1,8);assert(fresh!=old);
 assert(gate.End(1,old,8,true)==-1);
 assert(gate.End(1,fresh,8,false)==0);
 for(unsigned i=1;i<=256;i++)assert(gate.Begin(i,8)>0);
 assert(gate.Begin(257,8)==-1);
 gate.Reset(9);assert(gate.Begin(257,9)>0);
 std::cout<<"PASS: concurrent coalescing, bounded replay, stale/load isolation, capacity and release\n";
}
