// Fixed neighborhoods from Hadoop. The held-out evaluator and website share
// the same weighted prediction routine and the same training-only file.
#include <algorithm>
#include <cmath>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <string>
#include <tuple>
#include <vector>
using namespace std;
constexpr int K=30;

template<class T> vector<T> read_array(ifstream& f, int size) {
    vector<T> values(size);
    f.read(reinterpret_cast<char*>(values.data()), size * sizeof(T));
    return values;
}
struct Neighbors {
    vector<int> index;
    vector<double> weight;
    Neighbors(ifstream& f, int n): index(read_array<int>(f,n*K)), weight(read_array<double>(f,n*K)) {}
};
int lookup(const vector<int>& ids, int key) {
    auto it=lower_bound(ids.begin(),ids.end(),key);
    return it!=ids.end() && *it==key ? int(it-ids.begin()) : -1;
}
struct Prediction {
    double score=0, support=0;
};
template<class Rating>
Prediction predict(const Neighbors& neighbors, int row, Rating rating) {
    if (row<0) return {};
    double sum=0, weight=0;
    for (int p=row*K; p<(row+1)*K; ++p) {
        double stars=rating(neighbors.index[p]);
        if (stars>0) {
            sum+=stars*neighbors.weight[p];
            weight+=neighbors.weight[p];
        }
    }
    return {weight ? round(sum/weight*1e12)/1e12 : 0,weight};
}
struct Error {
    double absolute=0, squared=0;
    int covered=0;
    void add(Prediction p, double actual, double fallback) {
        if (p.support>0) ++covered;
        double diff=(p.support>0 ? p.score : fallback)-actual;
        absolute+=abs(diff);
        squared+=diff*diff;
    }
    void print(string model, int count) const {
        cout << model << ',' << count << ',' << covered << ',' << absolute/count << ',' << sqrt(squared/count) << '\n';
    }
};
using Ranked = vector<tuple<double,double,int>>;
void emit(char kind, Ranked& list, int limit) {
    sort(list.begin(),list.end());
    // Include ties at the cutoff so Rails can rank them by preferred genres.
    for (int i=0; i<int(list.size()); ++i) {
        if (i>=limit && get<0>(list[i])!=get<0>(list[limit-1])) break;
        auto [score,support,id]=list[i];
        cout << kind << ' ' << id << ' ' << -score << ' ' << -support << '\n';
    }
}

int main(int argc, char** argv) {
    if (argc<2) return 1;
    ifstream file(argv[1],ios::binary);
    file.exceptions(ios::failbit | ios::badbit);
    auto magic=read_array<char>(file,8);
    if (string(magic.begin(),magic.end())!="TOP30v01") return 2;
    auto header=read_array<int>(file,3);
    int n=header[0],m=header[1],nnz=header[2];
    auto users=read_array<int>(file,n), movies=read_array<int>(file,m);
    auto offset=read_array<int>(file,m+1), data=read_array<int>(file,nnz);
    Neighbors items(file,m), viewers(file,n);
    auto rating=[&](int user,int movie)->double {
        if (user<0 || movie<0) return 0;
        auto end=data.begin()+offset[movie+1];
        auto it=lower_bound(data.begin()+offset[movie],end,user*16);
        return it!=end && (*it>>4)==user ? (*it&15)/2.0 : 0;
    };
    auto user_prediction=[&](int user,int movie) {
        return predict(viewers,user,[&](int neighbor){return rating(neighbor,movie);});
    };
    cout << setprecision(12);
    if (argc==3 && string(argv[2])=="--evaluate") {
        double mean=0;
        for (int x:data) mean+=(x&15)/2.0;
        mean/=nnz;
        Error baseline,user_error,item_error;
        int uid,mid,count=0;
        double actual;
        while (cin >> uid >> mid >> actual) {
            int u=lookup(users,uid), i=lookup(movies,mid);
            if (rating(u,i)>0) return 3; // held-out rows cannot occur in training
            auto item=predict(items,i,[&](int neighbor){return rating(u,neighbor);});
            baseline.add({mean,1},actual,mean);
            user_error.add(user_prediction(u,i),actual,mean);
            item_error.add(item,actual,mean);
            ++count;
        }
        if (!cin.eof() || !count) return 4;
        cout << "Model,Ratings,Covered,MAE,RMSE\n";
        baseline.print("Training mean",count);
        user_error.print("User-based CF",count);
        item_error.print("Item-based CF",count);
        return 0;
    }

    vector<double> known(m),norm(n),dot(n);
    vector<int> shared(n);
    // MovieLens replays use their own precomputed row. A new visitor has
    // no MovieLens ID, so compute just that query row against training users.
    int row=0;
    if (argc==3) {
        row=lookup(users,stoi(argv[2]));
        if (row<0) return 5;
        for (int i=0;i<m;++i) known[i]=rating(row,i);
    } else {
        int id;
        double stars;
        while (cin >> id >> stars) {
            int i=lookup(movies,id);
            if (i>=0) known[i]=stars;
        }
    }
    double length=0;
    for (int i=0;i<m;++i) {
        length+=known[i]*known[i];
        for (int j=offset[i];j<offset[i+1];++j) {
            int u=data[j]>>4, r=data[j]&15;
            norm[u]+=r*r;
            dot[u]+=r*known[i];
            if (known[i]) ++shared[u];
        }
    }
    if (!length) return 0;
    if (argc==2) {
        Ranked closest;
        for (int u=0;u<n;++u)
            closest.emplace_back(-dot[u]/(sqrt(norm[u])*sqrt(length)),0,u);
        partial_sort(closest.begin(),closest.begin()+K,closest.end());
        for (int j=0;j<K;++j) {
            viewers.index[j]=get<2>(closest[j]);
            viewers.weight[j]=-get<0>(closest[j]);
        }
    }
    for (int j=row*K;j<(row+1)*K && viewers.weight[j]>0;++j) {
        int u=viewers.index[j];
        cout << "M " << users[u] << ' ' << viewers.weight[j] << ' ' << shared[u] << '\n';
    }
    Ranked item_scores,user_scores;
    for (int i=0;i<m;++i) {
        if (known[i]) continue;
        auto item=predict(items,i,[&](int neighbor){return known[neighbor];});
        auto user=user_prediction(row,i);
        if (item.support) item_scores.emplace_back(-item.score,-item.support,movies[i]);
        if (user.support) user_scores.emplace_back(-user.score,-user.support,movies[i]);
    }
    emit('I',item_scores,4);
    emit('U',user_scores,6);
}