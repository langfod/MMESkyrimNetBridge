#include "../include/MilkFullnessState.h"
#include <cassert>
#include <iostream>
#include <thread>
#include <vector>
using namespace MME::Fullness;
int main()
{
    assert(Classify(0,4)==Empty);
    assert(Classify(1,4)==BelowHalf);
    assert(Classify(2,4)==Half);
    assert(Classify(2.01F,4)==AboveHalf);
    assert(Classify(4,4)==Full && Classify(8,4)==Full);
    assert(Classify(-1,4)==Unknown && Classify(1,0)==Unknown);
    assert(Classify(NAN,4)==Unknown && Classify(1,INFINITY)==Unknown);
    for(int previous=-1;previous<=4;++previous) for(int next=-1;next<=4;++next) {
        const int packed=EncodeChange(previous,next);
        assert(packed/8-1==previous && packed%8-1==next);
    }
    assert(EncodeChange(-2,Full)==-2 && EncodeChange(-3,Full)==-3);
    Cache cache; const auto epoch=cache.Epoch();
    assert(cache.Read(20,1).state==Unknown);
    assert(cache.Publish(20,epoch,2.1F,4,true,35,1)==Unknown);
    assert(cache.Publish(20,epoch,2.2F,4,true,35,2)==-2);
    assert(!cache.IdleEligible(20,false,2));
    cache.Enable(true); assert(cache.IdleEligible(20,false,2));
    assert(!cache.IdleEligible(20,true,2));
    cache.Block(20,epoch,"animation",true);
    cache.Block(20,epoch,"breastfeeding",true);
    cache.Block(20,epoch,"animation",false);
    assert(!cache.IdleEligible(20,false,2));
    cache.Block(20,epoch,"breastfeeding",false);
    assert(cache.IdleEligible(20,false,2));
    cache.Enable(false); assert(!cache.IdleEligible(20,false,2));
    assert(cache.Read(20,2).state==AboveHalf); // API unaffected by idle toggle
    cache.Publish(20,epoch,8,4,true,35,3); cache.Enable(true);
    assert(cache.Read(20,3).percent==200 && cache.IdleEligible(20,true,3));
    assert(cache.Read(20,38).state==Unknown && !cache.IdleEligible(20,true,38));
    cache.Publish(20,epoch,4,8,false,35,40);
    assert(cache.Read(20,40).state==Half && !cache.IdleEligible(20,false,40));
    cache.Publish(30,epoch,4,4,true,35,40);
    cache.Publish(20,epoch,-1,-1,false,35,41);
    assert(cache.Read(20,41).state==Unknown && cache.Read(30,41).state==Full);
    cache.Reset();
    assert(cache.Read(30,41).state==Unknown);
    assert(cache.Publish(30,epoch,4,4,true,35,42)==-3);
    const auto next=cache.Epoch();
    std::vector<std::thread> workers;
    for(unsigned i=0;i<4;++i) workers.emplace_back([&,i]{
        for(int j=0;j<1000;++j) {
            cache.Publish(100+i,next,3,4,true,35,50);
            assert(cache.Read(100+i,50).state==AboveHalf);
            cache.Block(100+i,next,"owner",true);
            assert(!cache.IdleEligible(100+i,false,50));
            cache.Block(100+i,next,"owner",false);
        }
    });
    for(auto& worker:workers) worker.join();
    std::cout<<"PASS: fullness boundaries, expiry, capacity changes, owner blocks, toggle isolation, load epochs and 4000 concurrent refresh/read cycles\n";
}
