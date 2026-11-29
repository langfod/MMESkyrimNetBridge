#include "../include/ArousalFramework.h"
#include <cassert>

struct Type {
    const char* name;
    const Type* parent;
    const char* GetName() const { return name; }
    const Type* GetParent() const { return parent; }
};

int main() {
    const Type quest{"Quest", nullptr}, util{"slaUtilScr", &quest};
    const Type modern{"slaFrameworkScr", &quest}, legacy{"SlaFrameworkScr", &util};
    const Type sibling{"slaUtilScr", &modern}, unexpected{"Other", &quest};
    const Type unknown{"slaFrameworkScr", &unexpected}, orphan{"slaFrameworkScr", nullptr};
    assert(MME::ClassifyArousalFramework(&modern) == 0);
    assert(MME::ClassifyArousalFramework(&legacy) == 1);
    assert(MME::ClassifyArousalFramework(&sibling) == -1);
    assert(MME::ClassifyArousalFramework(&unknown) == -1);
    assert(MME::ClassifyArousalFramework(&orphan) == -1);
    assert(MME::ClassifyArousalFramework<Type>(nullptr) == -1);
}
