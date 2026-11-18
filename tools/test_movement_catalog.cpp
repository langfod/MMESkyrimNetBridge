#include "../include/MovementSoundCatalog.h"
#include <cassert>
#include <fstream>
#include <iostream>
#include <cstdio>
using namespace MME::MovementPlayback;
int main(int argc,char** argv) {
    assert(argc==2); std::ifstream file(argv[1]); const auto doc=nlohmann::json::parse(file);
    const auto rows=ParseCatalog(doc); assert(rows.size()>=2);
    for (int which=0;which<7;++which) {
        auto bad=doc;
        if(which==0)bad["sounds"][1]["id"]=bad["sounds"][0]["id"];
        if(which==1)bad["sounds"][0]["label"]=" NoNe ";
        if(which==2)bad["sounds"][0]["form"]="garbage";
        if(which==3)bad["sounds"][0]["id"]=1.5;
        if(which==4)bad["sounds"][0]["id"]=-1;
        if(which==5)bad["schemaVersion"]=99;
        if(which==6)bad["sounds"][0]["key"]=bad["sounds"][1]["key"];
        bool rejected=false; try{(void)ParseCatalog(bad);}catch(const std::exception&){rejected=true;} assert(rejected);
    }
    auto reordered=doc; std::reverse(reordered["sounds"].begin(),reordered["sounds"].end());
    const auto reverse=ParseCatalog(reordered); assert(reverse.front().id==rows.back().id && reverse.front().form==rows.back().form);
    auto extended=doc; auto extra=doc["sounds"][0];std::int32_t newID=0;for(const auto& row:rows)newID=std::max(newID,row.id);extra["id"]=++newID;extra["key"]="new_family";extra["label"]="New family";std::uint32_t freeForm=1;for(;;++freeForm){bool used=false;for(const auto& row:rows)used|=row.form==freeForm;if(!used)break;}
    char hex[7];std::snprintf(hex,sizeof(hex),"%06X",freeForm);extra["form"]=hex;extended["sounds"].push_back(extra);
    if(rows.size()<127)assert(ParseCatalog(extended).back().id==newID);
    std::cout<<"PASS: production catalog parser, stable identities, expansion and malformed data guards\n";
}
