# Cancer type prediction from TCGA RNA-seq

Which of five cancer types does a tumour sample come from, judging only by its gene expression? We trained and compared two neural network families on 2,797 primary tumours from The Cancer Genome Atlas (TCGA): a feed-forward network (FNN) and a Transformer that treats each gene as a token.

Course project for Deep Learning, MSc Applied Computational Life Sciences, ZHAW (spring 2026), by Triantafyllia Giora and Spyridon Margomenos.

## Result in one line

A one-hidden-layer FNN reaches **92.0% test accuracy** (macro F1 0.84). The best Transformer reaches **84.6%**. Both models get breast and lung tumours almost entirely right; nearly all remaining errors come from telling colon (COAD) and rectal (READ) tumours apart.

## Data

| Cancer type | TCGA project | Samples |
|---|---|---|
| Breast invasive carcinoma | BRCA | 1,099 |
| Lung adenocarcinoma | LUAD | 540 |
| Lung squamous cell carcinoma | LUSC | 511 |
| Colon adenocarcinoma | COAD | 481 |
| Rectum adenocarcinoma | READ | 166 |

STAR gene counts for 60,660 genes per sample, downloaded from the GDC with `TCGAbiolinks` (`src/tcga_download_dataset_script.R`). The data are not stored in this repository.

## Method

1. **Split:** stratified 68% train / 12% validation / 20% test (1,901 / 336 / 560 samples).
2. **Preprocessing, fitted on the training set only:** remove zero-variance genes, z-score each gene, keep the 256 genes with the highest ANOVA F-score.
3. **Imbalance:** weighted sampling plus class-weighted cross-entropy, since BRCA has 6.6 times more samples than READ.
4. **Models:** 6 FNN variants (depth, width, dropout) and 5 Transformer variants (width, depth, dropout). Each gene's value is projected into an embedding, and the Transformer attends across the 256 genes.
5. **Model choice:** early stopping and the choice of the best variant use the validation set only. The test set is used once, for the numbers below.

## Results

| Model (best on validation) | Val accuracy | Test accuracy | Test macro F1 |
|---|---|---|---|
| FNN-Shallow (1 × 256 units, dropout 0.3) | 0.935 | **0.920** | 0.84 |
| Transformer Base (2 layers, embed 64, dropout 0.1) | 0.890 | 0.846 | 0.76 |

All six FNN variants landed between 0.909 and 0.923 test accuracy, so more depth or width did not help. All five Transformers stayed between 0.820 and 0.863.

<p float="left">
  <img src="figures/fnn_shallow_confusion_matrix.png" width="48%" alt="Confusion matrix of the best FNN on the test set" />
  <img src="figures/transformer_confusion_matrix.png" width="48%" alt="Confusion matrix of the best Transformer on the test set" />
</p>

**Where the models fail.** Of the 45 test samples the FNN gets wrong, 35 are colon tumours called rectal or the other way round. Colon and rectal adenocarcinomas are molecularly very similar (TCGA studies them together as one colorectal cohort), and the label mostly reflects where in the bowel the tumour sits. The PCA of the training data already shows the two classes overlapping, while breast and the two lung types form their own clusters.

<img src="figures/pca_train.png" width="60%" alt="PCA of training samples coloured by cancer type" />

![Test accuracy of all variants](figures/all_variants_test_accuracy.png)

## Limitations and next steps

- Expression values are raw counts, z-scored per gene but not normalised for library size. Log-CPM or TPM is the standard next step.
- One random split; repeated splits or cross-validation would give error bars.
- The attention maps were inspected for single samples only, so they are a hint rather than a biological finding.
- An earlier version of the notebook used the test set for early stopping and model choice, which inflated its accuracies (FNN 0.936, Transformer 0.873). The current version fixes this.

## Run it

```bash
git clone https://github.com/triantafylliagiora/tcga-cancer-type-prediction.git
cd tcga-cancer-type-prediction
pip install -r requirements.txt

# 1. Download the data (R with TCGAbiolinks; downloads several GB from the GDC)
Rscript src/tcga_download_dataset_script.R   # writes tcga_multi_cancer_expression.csv
mv tcga_multi_cancer_expression.csv src/

# 2. Run the notebook
jupyter notebook src/dl_project_giora_margomenos.ipynb
```

The full notebook runs in about 35 minutes on a 4-core CPU (most of it is the Transformer). It uses a fixed seed (42).

## Repository

```text
src/
  dl_project_giora_margomenos.ipynb   # full analysis, with outputs
  tcga_download_dataset_script.R      # GDC download and merge
figures/                              # plots used in this README
documentation/                        # project brief, slides, papers we compared against
```

## References

- Khan J. et al. (2001). Classification and diagnostic prediction of cancers using gene expression profiling and artificial neural networks. *Nature Medicine* 7, 673–679.
- Kim B.H., Yu K., Lee P.C.W. (2020). Cancer classification of single-cell gene expression data by neural network. *Bioinformatics* 36(5), 1360–1366.
- Zhang T.H. et al. (2022). Transformer for gene expression modeling (T-GEM): an interpretable deep learning model for gene expression-based phenotype predictions. *Cancers* 14(19), 4763.
- Vaswani A. et al. (2017). Attention is all you need. *NeurIPS*.

## Authors

- **Triantafyllia Giora** ([@triantafylliagiora](https://github.com/triantafylliagiora))
- **Spyridon Margomenos** ([@the-nerd-sloth](https://github.com/the-nerd-sloth))

Forked from [the-nerd-sloth/dl-cancer-prediction](https://github.com/the-nerd-sloth/dl-cancer-prediction). MIT licence, see `LICENSE`.
