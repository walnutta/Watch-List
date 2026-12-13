// Hadoop Streaming mapper. Each input range owns complete query rows.
// Ratings are exact integer half-stars. Missing entries are zero.
#include <algorithm>
#include <cmath>
#include <fstream>
#include <iostream>
#include <sstream>
#include <vector>
#include <iomanip>
#include <stdexcept>
using namespace std;

struct Rating { int id, half; };
using Matrix = vector<vector<Rating>>;
struct Neighbor { int id; double weight; };
bool better(const Neighbor& a, const Neighbor& b) {
    return a.weight != b.weight ? a.weight > b.weight : a.id < b.id;
}

int main(int argc, char** argv) {
    if (argc != 3) return 2;
    bool user_mode = string(argv[1]) == "users";
    ifstream input(argv[2]);
    Matrix rows, columns;
    int u, i;
    double stars;
    while (input >> u >> i >> stars) {
        if (!user_mode) swap(u,i);
        if (u<1 || i<1 || stars<0.5 || stars>5 || stars*2!=int(stars*2)) return 3;
        if (u >= int(rows.size())) rows.resize(u+1);
        if (i >= int(columns.size())) columns.resize(i+1);
        rows[u].push_back({i,int(2*stars)});
        columns[i].push_back({u,int(2*stars)});
    }
    if (!input.eof() || rows.empty()) return 4;
    vector<int> ids;
    vector<double> norms(rows.size());
    for (int id=0; id<int(rows.size()); ++id) {
        if (rows[id].empty()) continue;
        ids.push_back(id);
        for (auto r: rows[id]) norms[id]+=r.half*r.half;
        norms[id]=sqrt(norms[id]);
    }
    int first, stop;
    while (cin >> first >> stop) {
        if (first<0 || stop>int(ids.size()) || first>=stop) return 5;
        vector<string> output(stop-first);
        #pragma omp parallel for schedule(dynamic, 8)
        for (int pos=first; pos<stop; ++pos) {
            int id=ids[pos];
            vector<int> dot(rows.size());
            for (auto r: rows[id])
                for (auto other: columns[r.id])
                    dot[other.id]+=r.half*other.half;
            vector<Neighbor> heap;
            heap.reserve(30);
            for (int other: ids) {
                if (other==id) continue;
                double weight=dot[other]/(norms[id]*norms[other]);
                Neighbor candidate{other,weight};
                if (heap.size()==30) {
                    if (!better(candidate,heap.front())) continue;
                    pop_heap(heap.begin(),heap.end(),better);
                    heap.pop_back();
                }
                heap.push_back(candidate);
                push_heap(heap.begin(),heap.end(),better);
            }
            sort_heap(heap.begin(),heap.end(),better);
            ostringstream line;
            line << setprecision(17) << id << '\t' << ids.size()-1;
            for (auto n:heap) line << '\t' << n.id << ':' << n.weight;
            output[pos-first]=line.str();
        }
        for (auto& line:output) cout << line << '\n';
        cout.flush();
        cerr << "reporter:status:Scored rows through " << stop << endl;
    }
}